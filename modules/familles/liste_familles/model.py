from __future__ import annotations

from collections.abc import Callable
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_articles import DArticles
from database.models.d_familles import DFamilles, DFamillesTypeFamille
from database.models.p_tvas import PTvas
from database.session import with_session
from services.list_pagination import ListPagination, PageResult
from services.logger import get_logger

TYPE_LABELS = {
    DFamillesTypeFamille.PRODUIT: "Marchandise",
    DFamillesTypeFamille.SERVICE: "Service",
    DFamillesTypeFamille.NUMERIQUE: "Numérique",
    DFamillesTypeFamille.MATIERE_PREMIERE: "Matière première",
}


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class ListeFamillesModel(QObject):
    dataChanged = Signal()
    busyChanged = Signal()
    loadFailed = Signal(str)
    deleteCompleted = Signal(int)
    deleteFailed = Signal(str)

    def __init__(self, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._logger = get_logger(__name__)
        self._records: list[dict[str, Any]] = []
        self._pagination = ListPagination()
        self._filters = {"code": "", "name": "", "type": ""}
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

    @Slot(str, str, str)
    def applyFilters(self, code: str, name: str, family_type: str) -> None:
        filters = {"code": code.strip(), "name": name.strip(), "type": family_type}
        if filters == self._filters:
            return
        self._filters = filters
        self.refresh()

    @Slot(str, str)
    def setSort(self, key: str, direction: str) -> None:
        if key not in {
            "code",
            "name",
            "description",
            "type",
            "vat",
            "stockTracked",
        } or direction not in {"asc", "desc"}:
            return
        if (key, direction) == (self._sort_key, self._sort_direction):
            return
        self._sort_key, self._sort_direction = key, direction
        self.refresh()

    @Slot("QVariantList")
    def deleteFamilies(self, family_ids: list[int]) -> None:
        ids = sorted({int(value) for value in family_ids if int(value) > 0})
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
            self._logger.exception("Family directory loading failed")
            return None

    @with_session()
    def _query_records(self, offset: int = 0, *, session: Session) -> PageResult:
        conditions: list[Any] = []
        if self._filters["code"]:
            conditions.append(DFamilles.code_famille.ilike(f"%{self._filters['code']}%"))
        if self._filters["name"]:
            conditions.append(DFamilles.nom_famille.ilike(f"%{self._filters['name']}%"))
        if self._filters["type"]:
            reverse_types = {label: value for value, label in TYPE_LABELS.items()}
            if family_type := reverse_types.get(self._filters["type"]):
                conditions.append(DFamilles.type_famille == family_type)
        sort_columns = {
            "code": DFamilles.code_famille,
            "name": DFamilles.nom_famille,
            "description": DFamilles.description,
            "type": DFamilles.type_famille,
            "vat": PTvas.taux,
            "stockTracked": DFamilles.suivi_stock,
        }
        sort_column = sort_columns[self._sort_key]
        ordering = sort_column.desc() if self._sort_direction == "desc" else sort_column.asc()
        total = session.scalar(select(func.count()).select_from(DFamilles).where(*conditions)) or 0
        rows = session.execute(
            select(DFamilles, PTvas.taux)
            .outerjoin(PTvas, DFamilles.tva_id == PTvas.id)
            .where(*conditions)
            .order_by(ordering, DFamilles.id)
            .offset(offset)
            .limit(self._pagination.page_size)
        ).all()
        return PageResult([self._serialize(family, vat) for family, vat in rows], int(total))

    @staticmethod
    def _serialize(family: DFamilles, vat: Any) -> dict[str, Any]:
        family_type = DFamillesTypeFamille(family.type_famille)
        return {
            "id": family.id,
            "code": family.code_famille,
            "name": family.nom_famille,
            "description": family.description or "",
            "type": TYPE_LABELS[family_type],
            "vat": float(vat or 0),
            "stockTracked": bool(family.suivi_stock),
        }

    def _delete(self, family_ids: list[int]) -> int | str:
        try:
            return self._delete_records(family_ids)
        except IntegrityError:
            return "family_in_use"
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Family deletion failed")
            return "service_unavailable"

    @with_session()
    def _delete_records(self, family_ids: list[int], *, session: Session) -> int | str:
        existing_ids = list(
            session.scalars(select(DFamilles.id).where(DFamilles.id.in_(family_ids)))
        )
        if len(existing_ids) != len(family_ids):
            return "not_found"
        article_count = session.scalar(
            select(func.count())
            .select_from(DArticles)
            .where(DArticles.famille_id.in_(existing_ids))
        )
        if article_count:
            return "family_in_use"
        session.execute(delete(DFamilles).where(DFamilles.id.in_(existing_ids)))
        return len(existing_ids)
