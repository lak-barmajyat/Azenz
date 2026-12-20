from __future__ import annotations

from datetime import date, datetime, time
from decimal import Decimal, InvalidOperation
from typing import Any

from sqlalchemy import delete, func, or_, select
from sqlalchemy.orm import Session

from database.models.d_document_reglements import DDocumentReglements
from database.models.d_documents import DDocuments
from database.models.d_reglements import (
    DReglements,
    DReglementsSensReglement,
    DReglementsStatutReglement,
)
from services.code_generation import next_available_code

MODE_VALUES = {
    "Virement Bancaire": "VIREMENT",
    "Chèque": "CHEQUE",
    "Traite": "TRAITE",
    "Espèces": "ESPECES",
    "Carte Bancaire": "CARTE",
}
MODE_LABELS = {value: label for label, value in MODE_VALUES.items()}


def next_payment_reference(session: Session, payment_date: date | None = None) -> str:
    effective_date = payment_date or date.today()
    prefix = f"REG-{effective_date.year}-"
    saved_codes = session.scalars(
        select(DReglements.code_reglement)
        .where(DReglements.code_reglement.like(f"{prefix}%"))
        .order_by(DReglements.id.desc())
    )
    return next_available_code(saved_codes, prefix=prefix, width=4)


def search_available_payments(
    session: Session,
    *,
    tier_id: int,
    direction: DReglementsSensReglement,
    field: str,
    query: str,
) -> list[dict[str, Any]]:
    normalized = query.strip()
    if tier_id <= 0 or field not in {"reference", "description"} or not normalized:
        return []
    escaped = normalized.replace("\\", "\\\\").replace("%", r"\%").replace("_", r"\_")
    pattern = f"%{escaped}%"
    criterion = (
        or_(
            DReglements.code_reglement.ilike(pattern, escape="\\"),
            DReglements.reference_piece.ilike(pattern, escape="\\"),
        )
        if field == "reference"
        else DReglements.description.ilike(pattern, escape="\\")
    )
    rows = session.scalars(
        select(DReglements)
        .where(
            DReglements.tier_id == tier_id,
            DReglements.sens_reglement == direction,
            DReglements.statut_reglement.in_(
                [
                    DReglementsStatutReglement.VALIDE,
                    DReglementsStatutReglement.IMPUTE_PARTIEL,
                ]
            ),
            DReglements.montant_restant > 0,
            criterion,
        )
        .order_by(DReglements.date_reglement.desc(), DReglements.id.desc())
        .limit(20)
    )
    return [
        {
            "id": payment.id,
            "paymentId": payment.id,
            "code": payment.code_reglement,
            "reference": payment.code_reglement,
            "pieceReference": payment.reference_piece or "",
            "description": payment.description or "",
            "amount": float(payment.montant_total),
            "remaining": float(payment.montant_restant),
            "date": payment.date_reglement.date().isoformat(),
            "method": MODE_LABELS.get(payment.mode_reglement or "", payment.mode_reglement or ""),
        }
        for payment in rows
    ]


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
        .where(
            DDocumentReglements.document_id == document_id,
            DReglements.statut_reglement != DReglementsStatutReglement.ANNULE,
        )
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
            .join(DReglements, DReglements.id == DDocumentReglements.reglement_id)
            .where(DDocumentReglements.document_id == document.id)
            .where(DReglements.statut_reglement != DReglementsStatutReglement.ANNULE)
            .order_by(DDocumentReglements.id)
            .with_for_update()
        )
    )
    existing_by_payment = {link.reglement_id: link for link in existing_links}
    retained_ids: set[int] = set()
    pending_links: list[dict[str, Any]] = []
    new_payments: list[dict[str, Any]] = []
    requested_payment_ids: set[int] = set()
    for row in payments:
        payment_id = int(row.get("paymentId") or 0)
        if payment_id:
            if payment_id in requested_payment_ids:
                raise ValueError("invalid_payment")
            requested_payment_ids.add(payment_id)
            if payment_id in existing_by_payment:
                retained_ids.add(payment_id)
            else:
                pending_links.append(row)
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
        select(func.coalesce(func.sum(DDocumentReglements.montant_affecte), 0))
        .join(DReglements, DReglements.id == DDocumentReglements.reglement_id)
        .where(
            DDocumentReglements.document_id == document.id,
            DReglements.statut_reglement != DReglementsStatutReglement.ANNULE,
        )
    )
    allocated = Decimal(allocated or 0)
    if allocated > document.montant_net_ttc:
        raise ValueError("invalid_allocation")

    available = document.montant_net_ttc - allocated
    for row in pending_links:
        payment_id = int(row["paymentId"])
        payment = session.scalar(
            select(DReglements).where(DReglements.id == payment_id).with_for_update()
        )
        try:
            requested = Decimal(str(row.get("allocatedAmount", "0"))).quantize(Decimal("0.000001"))
        except InvalidOperation as error:
            raise ValueError("invalid_payment") from error
        if (
            payment is None
            or payment.statut_reglement == DReglementsStatutReglement.ANNULE
            or payment.tier_id != document.tier_id
            or payment.sens_reglement != direction
            or requested <= 0
            or requested > payment.montant_restant
            or requested > available
        ):
            raise ValueError("invalid_allocation")
        session.add(
            DDocumentReglements(
                document_id=document.id,
                reglement_id=payment.id,
                montant_affecte=requested,
                type_affectation="REGLEMENT",
                cree_par=user_id,
            )
        )
        affected_payment_ids.add(payment.id)
        allocated += requested
        available -= requested

    used_codes = list(
        session.scalars(
            select(DReglements.code_reglement).order_by(DReglements.id.desc()).with_for_update()
        )
    )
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
        requested_code = str(row.get("code", "")).strip()
        if requested_code:
            if session.scalar(
                select(DReglements.id)
                .where(DReglements.code_reglement == requested_code)
                .with_for_update()
            ):
                raise ValueError("duplicate_payment_code")
            code = requested_code
        else:
            code = next_available_code(used_codes, prefix=f"REG-{payment_date.year}-", width=4)
        used_codes.insert(0, code)
        payment = DReglements(
            code_reglement=code,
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
