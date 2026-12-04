from __future__ import annotations

from datetime import date, datetime, time
from decimal import Decimal, InvalidOperation
from typing import Any

from sqlalchemy import delete, func, select
from sqlalchemy.orm import Session

from database.models.d_document_reglements import DDocumentReglements
from database.models.d_documents import DDocuments
from database.models.d_reglements import (
    DReglements,
    DReglementsSensReglement,
    DReglementsStatutReglement,
)
from services.code_generation import next_code

MODE_VALUES = {
    "Virement Bancaire": "VIREMENT",
    "Chèque": "CHEQUE",
    "Traite": "TRAITE",
    "Espèces": "ESPECES",
    "Carte Bancaire": "CARTE",
}
MODE_LABELS = {value: label for label, value in MODE_VALUES.items()}


def load_document_payments(session: Session, document_id: int) -> list[dict[str, Any]]:
    rows = session.execute(
        select(
            DReglements.id,
            DReglements.code_reglement,
            DReglements.description,
            DReglements.reference_piece,
            DReglements.montant_total,
            DReglements.mode_reglement,
            DReglements.date_reglement,
            DDocumentReglements.montant_affecte,
        )
        .join(DDocumentReglements, DDocumentReglements.reglement_id == DReglements.id)
        .where(DDocumentReglements.document_id == document_id)
        .order_by(DReglements.date_reglement, DReglements.id)
    ).all()
    return [
        {
            "id": row.id,
            "paymentId": row.id,
            "persisted": True,
            "code": row.code_reglement,
            "reference": row.reference_piece or "",
            "description": row.description or "",
            "amount": float(row.montant_total),
            "allocatedAmount": float(row.montant_affecte),
            "date": row.date_reglement.date().isoformat(),
            "method": MODE_LABELS.get(row.mode_reglement or "", row.mode_reglement or ""),
        }
        for row in rows
    ]


def sync_document_payments(
    session: Session,
    document: DDocuments,
    payments: list[dict[str, Any]],
    *,
    user_id: int | None,
    direction: DReglementsSensReglement,
) -> None:
    if not document.tier_id:
        raise ValueError("invalid_payment")
    existing_links = list(
        session.scalars(
            select(DDocumentReglements)
            .where(DDocumentReglements.document_id == document.id)
            .order_by(DDocumentReglements.id)
            .with_for_update()
        )
    )
    existing_by_payment = {link.reglement_id: link for link in existing_links}
    retained_ids: set[int] = set()
    new_payments: list[dict[str, Any]] = []
    for row in payments:
        payment_id = int(row.get("paymentId") or 0)
        if payment_id:
            if payment_id not in existing_by_payment or payment_id in retained_ids:
                raise ValueError("invalid_payment")
            retained_ids.add(payment_id)
        else:
            new_payments.append(row)

    removed_ids = set(existing_by_payment) - retained_ids
    affected_payment_ids = set(existing_by_payment)
    if removed_ids:
        session.execute(
            delete(DDocumentReglements).where(
                DDocumentReglements.document_id == document.id,
                DDocumentReglements.reglement_id.in_(removed_ids),
            )
        )
        session.flush()

    allocated = session.scalar(
        select(func.coalesce(func.sum(DDocumentReglements.montant_affecte), 0)).where(
            DDocumentReglements.document_id == document.id
        )
    )
    allocated = Decimal(allocated or 0)
    if allocated > document.montant_net_ttc:
        raise ValueError("invalid_allocation")

    last_code = session.scalar(
        select(DReglements.code_reglement)
        .order_by(DReglements.id.desc())
        .limit(1)
        .with_for_update()
    )
    available = document.montant_net_ttc - allocated
    for row in new_payments:
        try:
            amount = Decimal(str(row.get("amount", "0"))).quantize(Decimal("0.000001"))
            payment_date = date.fromisoformat(str(row.get("date", "")))
        except (InvalidOperation, ValueError) as error:
            raise ValueError("invalid_payment") from error
        description = str(row.get("description", "")).strip()
        if amount <= 0 or not description or available <= 0:
            raise ValueError("invalid_payment")
        allocation = min(amount, available)
        last_code = next_code(last_code, prefix=f"REG-{payment_date.year}-", width=4)
        payment = DReglements(
            code_reglement=last_code,
            tier_id=document.tier_id,
            date_reglement=datetime.combine(payment_date, time()),
            sens_reglement=direction,
            montant_total=amount,
            montant_affecte=allocation,
            montant_restant=amount - allocation,
            statut_reglement=_status(amount, allocation),
            utilisateur_id=user_id,
            description=description,
            mode_reglement=MODE_VALUES.get(str(row.get("method", ""))),
            reference_piece=str(row.get("reference", row.get("code", ""))).strip() or None,
            cree_par=user_id,
        )
        session.add(payment)
        session.flush()
        session.add(
            DDocumentReglements(
                document_id=document.id,
                reglement_id=payment.id,
                montant_affecte=allocation,
                type_affectation="REGLEMENT",
                cree_par=user_id,
            )
        )
        affected_payment_ids.add(payment.id)
        allocated += allocation
        available -= allocation

    session.flush()
    for payment_id in affected_payment_ids:
        stored_payment = session.scalar(
            select(DReglements).where(DReglements.id == payment_id).with_for_update()
        )
        if (
            stored_payment is None
            or stored_payment.statut_reglement == DReglementsStatutReglement.ANNULE
        ):
            raise ValueError("invalid_payment")
        if payment_id in retained_ids and (
            stored_payment.tier_id != document.tier_id or stored_payment.sens_reglement != direction
        ):
            raise ValueError("invalid_payment")
        payment_affected = Decimal(
            session.scalar(
                select(func.coalesce(func.sum(DDocumentReglements.montant_affecte), 0)).where(
                    DDocumentReglements.reglement_id == payment_id
                )
            )
            or 0
        )
        if payment_affected > stored_payment.montant_total:
            raise ValueError("invalid_allocation")
        stored_payment.montant_affecte = payment_affected
        stored_payment.montant_restant = stored_payment.montant_total - payment_affected
        stored_payment.statut_reglement = _status(stored_payment.montant_total, payment_affected)

    document.montant_paye = allocated
    document.montant_restant = document.montant_net_ttc - allocated


def _status(total: Decimal, affected: Decimal) -> DReglementsStatutReglement:
    if affected <= 0:
        return DReglementsStatutReglement.VALIDE
    if affected == total:
        return DReglementsStatutReglement.IMPUTE_TOTAL
    return DReglementsStatutReglement.IMPUTE_PARTIEL
