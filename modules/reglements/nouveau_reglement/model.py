from __future__ import annotations

from collections.abc import Callable
from datetime import date, datetime
from decimal import Decimal, InvalidOperation
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_document_reglements import DDocumentReglements
from database.models.d_documents import DDocuments
from database.models.d_reglements import (
    DReglements,
    DReglementsSensReglement,
    DReglementsStatutReglement,
)
from database.models.d_tiers import DTiers
from database.models.p_types_documents import PTypesDocuments
from database.session import with_session
from services.base_model import BaseModel
from services.code_generation import next_available_code
from services.logger import get_logger
from services.user_session import UserSession


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class NouveauReglementModel(BaseModel):
    busyChanged = Signal()
    optionsChanged = Signal()
    paymentLoaded = Signal(dict, list)
    loadFailed = Signal(str)
    paymentSaved = Signal(int, str)
    codeGenerated = Signal(str)
    codeGenerationFailed = Signal(str)
    saveFailed = Signal(str)

    _MODE_VALUES = {
        "Virement Bancaire": "VIREMENT",
        "Chèque": "CHEQUE",
        "Traite": "TRAITE",
        "Espèces": "ESPECES",
        "Carte Bancaire": "CARTE",
    }

    def __init__(
        self,
        parent: QObject | None = None,
        *,
        user_session: UserSession | None = None,
        unsaved_changes_manager: Any = None,
    ) -> None:
        super().__init__(
            parent,
            unsaved_changes_manager=unsaved_changes_manager,
            form_id="payment",
            form_title="Règlement",
            form_page="payments/edit",
        )
        self._logger = get_logger(__name__)
        self._user_session = user_session or UserSession()
        self._worker: _Worker | None = None
        self._operation = ""
        self._closing = False
        self._tiers: list[dict[str, Any]] = []
        self._documents: list[dict[str, Any]] = []

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Property(list, notify=optionsChanged)
    def tiers(self) -> list[dict[str, Any]]:
        return self._tiers

    @Property(list, notify=optionsChanged)
    def documents(self) -> list[dict[str, Any]]:
        return self._documents

    def _start(self, operation: str, callback: Callable[[], Any]) -> None:
        self._operation = operation
        self._worker = _Worker(callback, self)
        self._worker.finished.connect(self._complete)
        self.busyChanged.emit()
        self._worker.start()

    @Slot()
    def _complete(self) -> None:
        worker = self._worker
        if worker is None:
            return
        operation, result = self._operation, worker.result
        self._worker = None
        self._operation = ""
        self.busyChanged.emit()
        worker.deleteLater()
        if operation == "load":
            if not isinstance(result, dict) or "error" in result:
                self.loadFailed.emit(str(result.get("error", "service_unavailable")))
                return
            self._tiers = result["tiers"]
            self._documents = result["documents"]
            self.optionsChanged.emit()
            self.paymentLoaded.emit(result["payment"], result["allocations"])
        elif operation == "save":
            if not isinstance(result, dict) or "error" in result:
                self.reportSaveFailure()
                self.saveFailed.emit(str(result.get("error", "service_unavailable")))
            else:
                self.acceptCurrentDraft()
                self.paymentSaved.emit(int(result["id"]), str(result["code"]))
        elif operation == "code":
            if isinstance(result, str):
                self.codeGenerated.emit(result)
            else:
                self.codeGenerationFailed.emit("service_unavailable")

    @Slot(str, int, str)
    def openPayment(self, action: str, payment_id: int, category: str) -> None:
        if self.busy or self._closing:
            return
        self._start("load", lambda: self._load(action, payment_id, category))

    @Slot(dict)
    def savePayment(self, payload: dict[str, Any]) -> None:
        if self.busy or self._closing:
            return
        self.updateDraft(payload)
        self._start("save", lambda: self._save(payload))

    @Slot(str)
    def generateCode(self, payment_date: str) -> None:
        if self.busy or self._closing:
            return
        try:
            year = date.fromisoformat(payment_date).year
        except ValueError:
            year = date.today().year
        self._start("code", lambda: self._load_code(year))

    def _load_code(self, year: int) -> str | None:
        try:
            return self._query_next_code(year)
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Payment code generation failed")
            return None

    @with_session()
    def _query_next_code(self, year: int, *, session: Session) -> str:
        return self._next_payment_code(session, year)

    @staticmethod
    def _next_payment_code(session: Session, year: int, *, lock: bool = False) -> str:
        prefix = f"REG-{year}-"
        statement = (
            select(DReglements.code_reglement)
            .where(DReglements.code_reglement.like(f"{prefix}%"))
            .order_by(DReglements.id.desc())
        )
        if lock:
            statement = statement.with_for_update()
        return next_available_code(session.scalars(statement), prefix=prefix, width=4)

    @Slot()
    def shutdown(self) -> None:
        self._closing = True
        if self._worker is not None:
            self._worker.wait()
            self._complete()

    def _load(self, action: str, payment_id: int, category: str) -> dict[str, Any]:
        try:
            return self._load_editor(action, payment_id, category)
        except (SQLAlchemyError, RuntimeError, ValueError):
            self._logger.exception("Payment editor loading failed")
            return {"error": "service_unavailable"}

    @with_session()
    def _load_editor(
        self, action: str, payment_id: int, category: str, *, session: Session
    ) -> dict[str, Any]:
        tier_type = "FOURNISSEUR" if category == "fournisseurs" else "CLIENT"
        tiers = list(
            session.execute(
                select(DTiers.id, DTiers.code_tiers, DTiers.raison_sociale)
                .where(DTiers.type_tiers == tier_type)
                .order_by(DTiers.raison_sociale)
            ).all()
        )
        payment = session.get(DReglements, payment_id) if payment_id else None
        if payment_id and payment is None:
            return {"error": "not_found"}
        existing_allocations = list(
            session.execute(
                select(
                    DDocumentReglements.document_id,
                    DDocumentReglements.montant_affecte,
                    DDocuments.code_document,
                    DDocuments.date_document,
                    DDocuments.montant_net_ttc,
                    DDocuments.montant_paye,
                    DDocuments.montant_restant,
                    PTypesDocuments.nom_type_document,
                )
                .join(DDocuments, DDocumentReglements.document_id == DDocuments.id)
                .join(PTypesDocuments, DDocuments.type_document_id == PTypesDocuments.id)
                .where(DDocumentReglements.reglement_id == payment_id)
            ).all()
        )
        allocated_ids = [row.document_id for row in existing_allocations]
        existing_amounts = {
            row.document_id: Decimal(row.montant_affecte) for row in existing_allocations
        }
        documents = list(
            session.execute(
                select(
                    DDocuments.id,
                    DDocuments.tier_id,
                    DDocuments.code_document,
                    DDocuments.date_document,
                    DDocuments.montant_net_ttc,
                    DDocuments.montant_paye,
                    DDocuments.montant_restant,
                    PTypesDocuments.nom_type_document,
                )
                .join(PTypesDocuments, DDocuments.type_document_id == PTypesDocuments.id)
                .where(
                    DDocuments.supprime == 0,
                    DDocuments.status != "ANNULE",
                    PTypesDocuments.actif == 1,
                    PTypesDocuments.impacte_reglement == 1,
                    PTypesDocuments.domaine == ("ACHAT" if tier_type == "FOURNISSEUR" else "VENTE"),
                )
                .order_by(DDocuments.date_document.desc())
            ).all()
        )
        active_amounts = self._active_document_allocations(
            session, [document.id for document in documents]
        )
        generated_code = self._next_payment_code(session, date.today().year)
        duplicate = action == "duplicate"
        raw_status = (
            str(getattr(payment.statut_reglement, "value", payment.statut_reglement))
            if payment is not None
            else "BROUILLON"
        )
        document_options = []
        for document in documents:
            active_amount = max(
                active_amounts.get(document.id, Decimal(0)),
                Decimal(document.montant_paye or 0),
            )
            available = (
                document.montant_net_ttc
                - active_amount
                + existing_amounts.get(document.id, Decimal(0))
            )
            if available <= 0 and document.id not in allocated_ids:
                continue
            document_options.append(
                {
                    "text": f"{document.code_document} - {available:.2f} MAD",
                    "value": document.id,
                    "tierId": document.tier_id,
                    "remaining": float(available),
                    "code": document.code_document,
                    "type": document.nom_type_document,
                    "date": document.date_document.strftime("%d/%m/%Y"),
                    "total": float(document.montant_net_ttc),
                    "paid": float(active_amount),
                }
            )
        payment_data = {
            "id": 0 if duplicate else payment_id,
            "code": generated_code if payment is None or duplicate else payment.code_reglement,
            "automaticCode": payment is None or duplicate,
            "tierId": payment.tier_id if payment is not None else 0,
            "date": (
                payment.date_reglement.date().isoformat()
                if payment is not None
                else date.today().isoformat()
            ),
            "mode": self._mode_label(payment.mode_reglement) if payment is not None else "",
            "amount": str(payment.montant_total) if payment is not None else "",
            "reference": (payment.reference_piece or "") if payment is not None else "",
            "description": (payment.description or "") if payment is not None else "",
            "status": self._editable_status(payment) if payment is not None else "Brouillon",
            "category": category,
            "financialLocked": raw_status != "BROUILLON" and not duplicate,
            "readOnly": raw_status == "ANNULE" and not duplicate,
        }
        return {
            "tiers": [
                {"text": f"{tier.raison_sociale} ({tier.code_tiers})", "value": tier.id}
                for tier in tiers
            ],
            "documents": document_options,
            "payment": payment_data,
            "allocations": []
            if duplicate
            else [
                {
                    "id": row.document_id,
                    "documentId": row.document_id,
                    "documentCode": row.code_document,
                    "documentType": row.nom_type_document,
                    "date": row.date_document.strftime("%d/%m/%Y"),
                    "total": float(row.montant_net_ttc),
                    "paid": float(row.montant_paye),
                    "remaining": float(row.montant_restant),
                    "amount": float(row.montant_affecte),
                }
                for row in existing_allocations
            ],
        }

    def _save(self, payload: dict[str, Any]) -> dict[str, Any]:
        try:
            return self._persist(payload)
        except ValueError as error:
            return {"error": str(error)}
        except IntegrityError:
            self._logger.exception("Payment code is duplicated")
            return {"error": "duplicate_code"}
        except (InvalidOperation, SQLAlchemyError, RuntimeError, TypeError):
            self._logger.exception("Payment saving failed")
            return {"error": "service_unavailable"}

    @with_session()
    def _persist(self, payload: dict[str, Any], *, session: Session) -> dict[str, Any]:
        payment_id = int(payload.get("id") or 0)
        tier_id = int(payload.get("tierId") or 0)
        amount = Decimal(str(payload.get("amount", "0")).replace(",", "."))
        if tier_id <= 0 or amount <= 0:
            raise ValueError("invalid_payment")
        payment_date = date.fromisoformat(str(payload.get("date", "")))
        tier = session.get(DTiers, tier_id)
        if tier is None:
            raise ValueError("invalid_tier")
        payment = (
            session.scalar(
                select(DReglements).where(DReglements.id == payment_id).with_for_update()
            )
            if payment_id
            else None
        )
        if payment_id and payment is None:
            raise ValueError("not_found")
        if payment is not None and payment.statut_reglement == DReglementsStatutReglement.ANNULE:
            raise ValueError("cancelled_payment")

        previous = (
            list(
                session.scalars(
                    select(DDocumentReglements)
                    .where(DDocumentReglements.reglement_id == payment_id)
                    .order_by(DDocumentReglements.document_id)
                    .with_for_update()
                )
            )
            if payment_id
            else []
        )
        previous_by_document = {row.document_id: Decimal(row.montant_affecte) for row in previous}
        requested_mode = self._MODE_VALUES.get(str(payload.get("mode", "")), "") or None
        existing_status = (
            str(getattr(payment.statut_reglement, "value", payment.statut_reglement))
            if payment is not None
            else ""
        )
        if (
            payment is not None
            and existing_status != "BROUILLON"
            and (
                tier_id != payment.tier_id
                or amount != payment.montant_total
                or payment_date != payment.date_reglement.date()
                or requested_mode != payment.mode_reglement
            )
        ):
            raise ValueError("locked_payment")
        allocations = payload.get("allocations") or []
        allocation_by_document: dict[int, Decimal] = {}
        for allocation in allocations:
            document_id = int(allocation.get("documentId") or 0)
            allocated = Decimal(str(allocation.get("amount", "0")).replace(",", "."))
            if document_id <= 0 or allocated <= 0 or document_id in allocation_by_document:
                raise ValueError("invalid_allocation")
            allocation_by_document[document_id] = allocated
        affected = sum(allocation_by_document.values(), Decimal(0))
        if affected > amount:
            raise ValueError("overallocated_payment")

        document_ids = sorted(set(previous_by_document) | set(allocation_by_document))
        expected_domain = (
            "ACHAT"
            if getattr(tier.type_tiers, "value", tier.type_tiers) == "FOURNISSEUR"
            else "VENTE"
        )
        documents = {
            document.id: document
            for document in session.scalars(
                select(DDocuments)
                .join(PTypesDocuments, DDocuments.type_document_id == PTypesDocuments.id)
                .where(DDocuments.id.in_(document_ids), DDocuments.supprime == 0)
                .where(
                    DDocuments.status != "ANNULE",
                    PTypesDocuments.actif == 1,
                    PTypesDocuments.impacte_reglement == 1,
                    PTypesDocuments.domaine == expected_domain,
                )
                .order_by(DDocuments.id)
                .with_for_update()
            )
        }
        if len(documents) != len(document_ids):
            raise ValueError("invalid_document")
        active_amounts = self._active_document_allocations(
            session, document_ids, excluding_payment_id=payment_id
        )
        for document_id in document_ids:
            document = documents[document_id]
            allocated = allocation_by_document.get(document_id, Decimal(0))
            cached_without_current = max(
                Decimal(0),
                Decimal(document.montant_paye or 0)
                - previous_by_document.get(document_id, Decimal(0)),
            )
            already_allocated = max(
                active_amounts.get(document_id, Decimal(0)), cached_without_current
            )
            available = document.montant_net_ttc - already_allocated
            if document.tier_id != tier_id or allocated > available:
                raise ValueError("invalid_allocation")
            document.montant_paye = already_allocated + allocated
            document.montant_restant = document.montant_net_ttc - document.montant_paye

        if payment is None:
            code = (
                self._next_payment_code(session, payment_date.year, lock=True)
                if payload.get("automaticCode", True)
                else str(payload.get("code", "")).strip()
            )
            if not code:
                raise ValueError("invalid_code")
            payment = DReglements(code_reglement=code)
            session.add(payment)
        else:
            code = str(payload.get("code", "")).strip()
            if not code:
                raise ValueError("invalid_code")
            payment.code_reglement = code
        duplicate_code = session.scalar(
            select(DReglements.id).where(
                DReglements.code_reglement == payment.code_reglement,
                DReglements.id != (payment.id or 0),
            )
        )
        if duplicate_code is not None:
            raise ValueError("duplicate_code")
        payment.tier_id = tier_id
        payment.utilisateur_id = self._user_session.user_id
        payment.cree_par = payment.cree_par or self._user_session.user_id
        payment.date_reglement = datetime.combine(payment_date, datetime.min.time())
        payment.description = str(payload.get("description", "")).strip() or None
        payment.reference_piece = str(payload.get("reference", "")).strip() or None
        payment.mode_reglement = requested_mode
        payment.sens_reglement = (
            DReglementsSensReglement.SORTIE
            if getattr(tier.type_tiers, "value", tier.type_tiers) == "FOURNISSEUR"
            else DReglementsSensReglement.ENTREE
        )
        payment.montant_total = amount
        payment.montant_affecte = affected
        payment.montant_restant = amount - affected
        requested_status = str(payload.get("status", "Brouillon"))
        payment.statut_reglement = self._status(requested_status, affected, amount)
        session.flush()
        if previous:
            session.execute(
                delete(DDocumentReglements).where(DDocumentReglements.reglement_id == payment.id)
            )
        session.add_all(
            DDocumentReglements(
                document_id=document_id,
                reglement_id=payment.id,
                montant_affecte=allocated,
                type_affectation="REGLEMENT",
                cree_par=self._user_session.user_id,
            )
            for document_id, allocated in allocation_by_document.items()
        )
        return {"id": payment.id, "code": payment.code_reglement}

    @staticmethod
    def _active_document_allocations(
        session: Session,
        document_ids: list[int],
        *,
        excluding_payment_id: int = 0,
    ) -> dict[int, Decimal]:
        if not document_ids:
            return {}
        statement = (
            select(
                DDocumentReglements.document_id,
                func.coalesce(func.sum(DDocumentReglements.montant_affecte), 0),
            )
            .join(DReglements, DReglements.id == DDocumentReglements.reglement_id)
            .where(
                DDocumentReglements.document_id.in_(document_ids),
                DReglements.statut_reglement != DReglementsStatutReglement.ANNULE,
            )
            .group_by(DDocumentReglements.document_id)
        )
        if excluding_payment_id:
            statement = statement.where(DDocumentReglements.reglement_id != excluding_payment_id)
        return {
            int(document_id): Decimal(amount)
            for document_id, amount in session.execute(statement).all()
        }

    @classmethod
    def _mode_label(cls, value: str | None) -> str:
        return next((label for label, raw in cls._MODE_VALUES.items() if raw == value), value or "")

    @staticmethod
    def _editable_status(payment: DReglements) -> str:
        value = getattr(payment.statut_reglement, "value", payment.statut_reglement)
        return {"BROUILLON": "Brouillon", "IMPAYE": "Impayé"}.get(str(value), "Validé")

    @staticmethod
    def _status(requested: str, affected: Decimal, amount: Decimal) -> DReglementsStatutReglement:
        if requested == "Brouillon" and affected == 0:
            return DReglementsStatutReglement.BROUILLON
        if requested == "Impayé" and affected == 0:
            return DReglementsStatutReglement.IMPAYE
        if affected == 0:
            return DReglementsStatutReglement.VALIDE
        if affected == amount:
            return DReglementsStatutReglement.IMPUTE_TOTAL
        return DReglementsStatutReglement.IMPUTE_PARTIEL
