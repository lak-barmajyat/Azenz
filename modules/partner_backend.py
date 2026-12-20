from __future__ import annotations

from collections.abc import Callable
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_documents import DDocuments
from database.models.d_reglements import DReglements
from database.models.d_tiers import DTiers, DTiersTypeTiers
from database.session import with_session
from services.base_model import BaseModel
from services.code_generation import next_available_code
from services.list_pagination import ListPagination, PageResult
from services.logger import get_logger
from services.user_session import UserSession


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class PartnerListModel(QObject):
    dataChanged = Signal()
    busyChanged = Signal()
    loadFailed = Signal(str)
    deleteCompleted = Signal(int)
    deleteFailed = Signal(str)

    def __init__(
        self,
        tier_type: DTiersTypeTiers,
        parent: QObject | None = None,
    ) -> None:
        super().__init__(parent)
        self._logger = get_logger(__name__)
        self._tier_type = tier_type
        self._records: list[dict[str, Any]] = []
        self._pagination = ListPagination()
        self._filters = {"code": "", "name": ""}
        self._sort_key = "code"
        self._sort_direction = "asc"
        self._worker: _Worker | None = None
        self._operation = ""
        self._closing = False
        self._reload_pending = False

    @Property(list, notify=dataChanged)
    def records(self) -> list[dict[str, Any]]:
        return self._records

    @Property(int, notify=dataChanged)
    def totalCount(self) -> int:
        return self._pagination.total_count

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Slot()
    def refresh(self) -> None:
        if self._closing:
            return
        if self.busy:
            self._reload_pending = True
            self._pagination.reset()
            self._records = []
            self.dataChanged.emit()
            return
        self._pagination.reset()
        self._records = []
        self.dataChanged.emit()
        self._start("load", lambda: self._load_page(0))

    @Slot()
    def loadMore(self) -> None:
        if self.busy or self._closing or not self._pagination.has_more:
            return
        self._start("append", lambda: self._load_page(self._pagination.offset))

    @Slot(str, str)
    def applyFilters(self, code: str, name: str) -> None:
        filters = {"code": code.strip(), "name": name.strip()}
        if filters == self._filters:
            return
        self._filters = filters
        self.refresh()

    @Slot(str, str)
    def setSort(self, key: str, direction: str) -> None:
        if key not in {"code", "name", "description"} or direction not in {"asc", "desc"}:
            return
        if (key, direction) == (self._sort_key, self._sort_direction):
            return
        self._sort_key, self._sort_direction = key, direction
        self.refresh()

    @Slot("QVariantList")
    def deletePartners(self, partner_ids: list[int]) -> None:
        ids = sorted({int(value) for value in partner_ids if int(value) > 0})
        if not ids or self.busy or self._closing:
            return
        self._start("delete", lambda: self._delete(ids))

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
        if self._reload_pending and operation in {"load", "append"}:
            self._reload_pending = False
            self.refresh()
            return
        if operation in {"load", "append"}:
            if isinstance(result, PageResult):
                if operation == "append":
                    self._pagination.append(result)
                else:
                    self._pagination.replace(result)
                self._records = self._pagination.records
                self.dataChanged.emit()
            else:
                self.loadFailed.emit("service_unavailable")
            return
        if isinstance(result, int):
            self.deleteCompleted.emit(result)
            self.refresh()
        else:
            self.deleteFailed.emit(str(result or "service_unavailable"))

    @Slot()
    def shutdown(self) -> None:
        self._closing = True
        if self._worker is not None:
            self._worker.wait()
            self._complete()

    def _load_page(self, offset: int) -> PageResult | None:
        try:
            return self._query_records(offset)
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Partner directory loading failed")
            return None

    @with_session()
    def _query_records(self, offset: int = 0, *, session: Session) -> PageResult:
        conditions = [DTiers.type_tiers == self._tier_type]
        if self._filters["code"]:
            conditions.append(DTiers.code_tiers.ilike(f"%{self._filters['code']}%"))
        if self._filters["name"]:
            conditions.append(DTiers.raison_sociale.ilike(f"%{self._filters['name']}%"))
        sort_columns = {
            "code": DTiers.code_tiers,
            "name": DTiers.raison_sociale,
            "description": func.coalesce(DTiers.commentaire, DTiers.nom_commercial, ""),
        }
        sort_column = sort_columns[self._sort_key]
        ordering = sort_column.desc() if self._sort_direction == "desc" else sort_column.asc()
        total = session.scalar(select(func.count()).select_from(DTiers).where(*conditions)) or 0
        rows = session.scalars(
            select(DTiers)
            .where(*conditions)
            .order_by(ordering, DTiers.id)
            .offset(offset)
            .limit(self._pagination.page_size)
        ).all()
        return PageResult([self._serialize(record) for record in rows], int(total))

    @staticmethod
    def _serialize(record: DTiers) -> dict[str, Any]:
        return {
            "id": record.id,
            "code": record.code_tiers,
            "name": record.raison_sociale,
            "description": record.commentaire or record.nom_commercial or "",
            "commercialName": record.nom_commercial or "",
            "phone": record.telephone or "",
            "secondaryPhone": record.telephone_secondaire or "",
            "email": record.email or "",
            "address": record.adresse or "",
            "postalCode": record.code_postal or "",
            "city": record.ville or "",
            "taxId": record.identifiant_fiscal or "",
            "ice": record.ice or "",
            "comment": record.commentaire or "",
        }

    def _delete(self, partner_ids: list[int]) -> int | str:
        try:
            return self._delete_records(partner_ids)
        except IntegrityError:
            return "tier_in_use"
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Partner deletion failed")
            return "service_unavailable"

    @with_session()
    def _delete_records(self, partner_ids: list[int], *, session: Session) -> int | str:
        existing_ids = list(
            session.scalars(
                select(DTiers.id).where(
                    DTiers.id.in_(partner_ids),
                    DTiers.type_tiers == self._tier_type,
                )
            )
        )
        if len(existing_ids) != len(partner_ids):
            return "not_found"
        document_count = session.scalar(
            select(func.count()).select_from(DDocuments).where(DDocuments.tier_id.in_(existing_ids))
        )
        payment_count = session.scalar(
            select(func.count())
            .select_from(DReglements)
            .where(DReglements.tier_id.in_(existing_ids))
        )
        if document_count or payment_count:
            return "tier_in_use"
        session.execute(delete(DTiers).where(DTiers.id.in_(existing_ids)))
        return len(existing_ids)


class PartnerEditorModel(BaseModel):
    busyChanged = Signal()
    codeGenerated = Signal(str)
    codeGenerationFailed = Signal(str)
    validationFailed = Signal(str)
    partnerSaved = Signal(int, str)
    saveFailed = Signal(str)

    def __init__(
        self,
        tier_type: DTiersTypeTiers,
        parent: QObject | None = None,
        *,
        user_session: UserSession | None = None,
        unsaved_changes_manager: Any = None,
    ) -> None:
        form_id, form_title, form_page = {
            DTiersTypeTiers.CLIENT: ("client", "Client", "clients/new"),
            DTiersTypeTiers.FOURNISSEUR: ("supplier", "Fournisseur", "suppliers/new"),
        }[tier_type]
        super().__init__(
            parent,
            unsaved_changes_manager=unsaved_changes_manager,
            form_id=form_id,
            form_title=form_title,
            form_page=form_page,
        )
        self._logger = get_logger(__name__)
        self._tier_type = tier_type
        self._code_prefix, self._code_width = {
            DTiersTypeTiers.CLIENT: ("CLI-", 4),
            DTiersTypeTiers.FOURNISSEUR: ("FRN-", 4),
        }[tier_type]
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
    def savePartner(self, partner: dict[str, Any]) -> None:
        if self.busy or self._closing:
            return
        normalized = self._normalize(partner)
        if isinstance(normalized, str):
            self.validationFailed.emit(normalized)
            self.reportSaveFailure()
            return
        self.updateDraft(partner)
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
            self.partnerSaved.emit(result["id"], result["code"])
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
    def _normalize(partner: dict[str, Any]) -> dict[str, Any] | str:
        code = str(partner.get("code") or "").strip()
        name = str(partner.get("name") or "").strip()
        try:
            partner_id = int(partner.get("id") or 0)
        except (TypeError, ValueError):
            return "invalid_id"
        if partner_id < 0:
            return "invalid_id"
        automatic_code = bool(partner.get("automaticCode")) and partner_id == 0
        if not name or (not code and not automatic_code):
            return "required_fields"
        return {
            "id": partner_id,
            "code": code,
            "automaticCode": automatic_code,
            "name": name,
            "commercialName": PartnerEditorModel._optional_text(partner, "commercialName"),
            "phone": PartnerEditorModel._optional_text(partner, "phone"),
            "secondaryPhone": PartnerEditorModel._optional_text(partner, "secondaryPhone"),
            "email": PartnerEditorModel._optional_text(partner, "email"),
            "address": PartnerEditorModel._optional_text(partner, "address"),
            "postalCode": PartnerEditorModel._optional_text(partner, "postalCode"),
            "city": PartnerEditorModel._optional_text(partner, "city"),
            "taxId": PartnerEditorModel._optional_text(partner, "taxId"),
            "ice": PartnerEditorModel._optional_text(partner, "ice"),
            "comment": PartnerEditorModel._optional_text(partner, "comment"),
        }

    @staticmethod
    def _optional_text(partner: dict[str, Any], key: str) -> str | None:
        value = str(partner.get(key) or "").strip()
        return value or None

    def _load_code(self) -> str | None:
        try:
            return self._query_next_code()
        except (SQLAlchemyError, RuntimeError, ValueError):
            self._logger.exception("Partner code generation failed")
            return None

    @with_session()
    def _query_next_code(self, *, session: Session) -> str:
        return self._next_saved_code(session)

    def _next_saved_code(self, session: Session, *, lock: bool = False) -> str:
        statement = (
            select(DTiers.code_tiers)
            .where(
                DTiers.type_tiers == self._tier_type,
                DTiers.code_tiers.like(f"{self._code_prefix}%"),
            )
            .order_by(DTiers.id.desc())
        )
        if lock:
            statement = statement.with_for_update()
        return next_available_code(
            session.scalars(statement), prefix=self._code_prefix, width=self._code_width
        )

    def _save(self, partner: dict[str, Any], creator_id: int | None) -> dict[str, Any] | str:
        try:
            return self._save_record(partner, creator_id)
        except IntegrityError:
            return "duplicate_code"
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Partner save failed")
            return "service_unavailable"

    @with_session()
    def _save_record(
        self,
        partner: dict[str, Any],
        creator_id: int | None,
        *,
        session: Session,
    ) -> dict[str, Any] | str:
        partner_id = partner["id"]
        record = session.get(DTiers, partner_id) if partner_id else None
        if partner_id and (record is None or record.type_tiers != self._tier_type):
            return "not_found"
        if record is None:
            code = (
                self._next_saved_code(session, lock=True)
                if partner["automaticCode"]
                else partner["code"]
            )
            record = DTiers(
                code_tiers=code,
                raison_sociale=partner["name"],
                type_tiers=self._tier_type,
                cree_par=creator_id,
            )
            session.add(record)
        else:
            record.code_tiers = partner["code"]
        duplicate = session.scalar(
            select(DTiers.id).where(
                DTiers.type_tiers == self._tier_type,
                DTiers.code_tiers == record.code_tiers,
                DTiers.id != (record.id or 0),
            )
        )
        if duplicate is not None:
            return "duplicate_code"
        record.raison_sociale = partner["name"]
        record.nom_commercial = partner["commercialName"]
        record.telephone = partner["phone"]
        record.telephone_secondaire = partner["secondaryPhone"]
        record.email = partner["email"]
        record.adresse = partner["address"]
        record.code_postal = partner["postalCode"]
        record.ville = partner["city"]
        record.identifiant_fiscal = partner["taxId"]
        record.ice = partner["ice"]
        record.commentaire = partner["comment"]
        session.flush()
        return {"id": int(record.id), "code": record.code_tiers}
