from __future__ import annotations

from collections.abc import Callable
from decimal import Decimal, InvalidOperation
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_familles import DFamilles, DFamillesTypeFamille
from database.models.p_tvas import PTvas
from database.session import with_session
from services.base_model import BaseModel
from services.code_generation import next_available_code
from services.logger import get_logger
from services.user_session import UserSession

TYPE_VALUES = {
    "Marchandise": DFamillesTypeFamille.PRODUIT,
    "Service": DFamillesTypeFamille.SERVICE,
    "Numérique": DFamillesTypeFamille.NUMERIQUE,
    "Matière première": DFamillesTypeFamille.MATIERE_PREMIERE,
}


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class NouvelleFamilleModel(BaseModel):
    busyChanged = Signal()
    codeGenerated = Signal(str)
    codeGenerationFailed = Signal(str)
    validationFailed = Signal(str)
    familySaved = Signal(int, str)
    saveFailed = Signal(str)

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
            form_id="family",
            form_title="Famille",
            form_page="families/new",
        )
        self._logger = get_logger(__name__)
        self._user_session = user_session
        self._worker: _Worker | None = None
        self._operation = ""
        self._closing = False

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Slot()
    def generateCode(self) -> None:
        if self.busy or self._closing:
            return
        self._start("code", self._load_code)

    @Slot("QVariantMap")
    def saveFamily(self, family: dict[str, Any]) -> None:
        if self.busy or self._closing:
            return
        normalized = self._normalize(family)
        if isinstance(normalized, str):
            self.validationFailed.emit(normalized)
            self.reportSaveFailure()
            return
        self.updateDraft(family)
        creator_id = self._user_session.user_id if self._user_session else None
        self._start("save", lambda: self._save(normalized, creator_id))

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
        operation = self._operation
        result = worker.result
        self._worker = None
        self._operation = ""
        self.busyChanged.emit()
        worker.deleteLater()
        if self._closing:
            return
        if operation == "code":
            if isinstance(result, str):
                self.codeGenerated.emit(result)
            else:
                self.codeGenerationFailed.emit("service_unavailable")
        elif isinstance(result, dict):
            self.acceptCurrentDraft()
            self.familySaved.emit(result["id"], result["code"])
        else:
            self.reportSaveFailure()
            self.saveFailed.emit(str(result or "service_unavailable"))

    @Slot()
    def shutdown(self) -> None:
        self._closing = True
        if self._worker is not None:
            self._worker.wait()
            self._complete()

    @staticmethod
    def _normalize(family: dict[str, Any]) -> dict[str, Any] | str:
        code = str(family.get("code") or "").strip()
        name = str(family.get("name") or "").strip()
        try:
            family_id = int(family.get("id") or 0)
        except (TypeError, ValueError):
            return "invalid_id"
        if family_id < 0:
            return "invalid_id"
        automatic_code = bool(family.get("automaticCode")) and family_id == 0
        if not name or (not code and not automatic_code):
            return "required_fields"
        raw_type = str(family.get("type") or "")
        family_type = TYPE_VALUES.get(raw_type)
        if family_type is None:
            try:
                family_type = DFamillesTypeFamille(raw_type)
            except ValueError:
                return "invalid_type"
        try:
            vat = Decimal(str(family.get("vat") or 0))
        except (InvalidOperation, ValueError):
            return "invalid_vat"
        if vat < 0:
            return "invalid_vat"
        return {
            "id": family_id,
            "code": code,
            "automaticCode": automatic_code,
            "name": name,
            "description": str(family.get("description") or "").strip() or None,
            "type": family_type,
            "vat": vat,
            "stockTracked": bool(family.get("stockTracked", True)),
        }

    def _load_code(self) -> str | None:
        try:
            return self._query_next_code()
        except (SQLAlchemyError, RuntimeError, ValueError):
            self._logger.exception("Family code generation failed")
            return None

    @with_session()
    def _query_next_code(self, *, session: Session) -> str:
        return self._next_saved_code(session)

    @staticmethod
    def _next_saved_code(session: Session, *, lock: bool = False) -> str:
        statement = (
            select(DFamilles.code_famille)
            .where(DFamilles.code_famille.like("FAM-%"))
            .order_by(DFamilles.id.desc())
        )
        if lock:
            statement = statement.with_for_update()
        return next_available_code(session.scalars(statement), prefix="FAM-", width=4)

    def _save(self, family: dict[str, Any], creator_id: int | None) -> dict[str, Any] | str:
        try:
            return self._save_record(family, creator_id)
        except IntegrityError:
            return "duplicate_code"
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Family save failed")
            return "service_unavailable"

    @with_session()
    def _save_record(
        self,
        family: dict[str, Any],
        creator_id: int | None,
        *,
        session: Session,
    ) -> dict[str, Any] | str:
        family_id = family["id"]
        record = session.get(DFamilles, family_id) if family_id else None
        if family_id and record is None:
            return "not_found"
        tva_id = session.scalar(select(PTvas.id).where(PTvas.taux == family["vat"]))
        if tva_id is None:
            return "invalid_vat"
        if record is None:
            code = (
                self._next_saved_code(session, lock=True)
                if family["automaticCode"]
                else family["code"]
            )
            record = DFamilles(
                code_famille=code,
                nom_famille=family["name"],
                type_famille=family["type"],
                cree_par=creator_id,
            )
            session.add(record)
        else:
            record.code_famille = family["code"]
        code = record.code_famille
        duplicate = session.scalar(
            select(DFamilles.id).where(
                DFamilles.code_famille == code,
                DFamilles.id != (record.id or 0),
            )
        )
        if duplicate is not None:
            return "duplicate_code"
        record.nom_famille = family["name"]
        record.description = family["description"]
        record.type_famille = family["type"]
        record.suivi_stock = int(family["stockTracked"])
        record.tva_id = tva_id
        session.flush()
        return {"id": int(record.id), "code": record.code_famille}
