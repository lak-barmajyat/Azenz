from __future__ import annotations

from collections.abc import Callable
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import delete, func, select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_articles import DArticles
from database.models.d_familles import DFamilles
from database.models.d_stock import DStock
from database.models.p_tvas import PTvas
from database.session import with_session
from services.list_pagination import ListPagination, PageResult
from services.logger import get_logger


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class ListeArticlesModel(QObject):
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
        self._filters = {"code": "", "designation": "", "family": ""}
        self._sort_key = "code"
        self._sort_direction = "asc"
        self._families: list[dict[str, Any]] = []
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

    @Property(list, notify=dataChanged)
    def families(self) -> list[dict[str, Any]]:
        return self._families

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
    def applyFilters(self, code: str, designation: str, family: str) -> None:
        filters = {
            "code": code.strip(),
            "designation": designation.strip(),
            "family": family,
        }
        if filters == self._filters:
            return
        self._filters = filters
        self.refresh()

    @Slot(str, str)
    def setSort(self, key: str, direction: str) -> None:
        allowed = {
            "code",
            "designation",
            "stock",
            "family",
            "purchaseTtc",
            "saleHt",
            "vat",
            "saleTtc",
        }
        if key not in allowed or direction not in {"asc", "desc"}:
            return
        if (key, direction) == (self._sort_key, self._sort_direction):
            return
        self._sort_key, self._sort_direction = key, direction
        self.refresh()

    @Slot("QVariantList")
    def deleteArticles(self, article_ids: list[int]) -> None:
        ids = sorted({int(value) for value in article_ids if int(value) > 0})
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
            if result is None:
                self.loadFailed.emit("service_unavailable")
                return
            page = result["page"]
            if operation == "append":
                self._pagination.append(page)
            else:
                self._pagination.replace(page)
            self._records = self._pagination.records
            self._families = result["families"]
            self.dataChanged.emit()
            return
        if result == "referenced":
            self.deleteFailed.emit("article_in_use")
        elif not isinstance(result, int):
            self.deleteFailed.emit("service_unavailable")
        else:
            self.deleteCompleted.emit(result)
            self.refresh()

    @Slot()
    def shutdown(self) -> None:
        self._closing = True
        if self._worker is not None:
            self._worker.wait()
            self._complete()

    def _load_page(self, offset: int) -> dict[str, Any] | None:
        try:
            return self._query_data(offset)
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Article catalogue loading failed")
            return None

    @with_session()
    def _query_data(self, offset: int = 0, *, session: Session) -> dict[str, Any]:
        conditions: list[Any] = []
        if self._filters["code"]:
            conditions.append(DArticles.code_article.ilike(f"%{self._filters['code']}%"))
        if self._filters["designation"]:
            conditions.append(DArticles.designation.ilike(f"%{self._filters['designation']}%"))
        if self._filters["family"]:
            conditions.append(DFamilles.nom_famille == self._filters["family"])
        sort_columns = {
            "code": DArticles.code_article,
            "designation": DArticles.designation,
            "stock": func.coalesce(DStock.quantite_stock, 0),
            "family": DFamilles.nom_famille,
            "purchaseTtc": DArticles.prix_achat_ttc,
            "saleHt": DArticles.prix_vente_ht,
            "vat": PTvas.taux,
            "saleTtc": DArticles.prix_vente_ttc,
        }
        sort_column = sort_columns[self._sort_key]
        ordering = sort_column.desc() if self._sort_direction == "desc" else sort_column.asc()
        count_statement = (
            select(func.count())
            .select_from(DArticles)
            .outerjoin(DFamilles, DArticles.famille_id == DFamilles.id)
            .where(*conditions)
        )
        total = session.scalar(count_statement) or 0
        rows = session.execute(
            select(
                DArticles.id,
                DArticles.code_article,
                DArticles.designation,
                DArticles.type_article,
                DArticles.suivi_stock,
                DArticles.quantite_min_stock,
                DArticles.prix_achat_ht,
                DArticles.prix_achat_ttc,
                DArticles.prix_vente_ht,
                DArticles.prix_vente_ttc,
                DArticles.image_url,
                DArticles.famille_id,
                DFamilles.code_famille,
                DFamilles.nom_famille,
                PTvas.taux,
                func.coalesce(DStock.quantite_stock, 0).label("stock"),
            )
            .outerjoin(DFamilles, DArticles.famille_id == DFamilles.id)
            .outerjoin(PTvas, DArticles.tva_id == PTvas.id)
            .outerjoin(DStock, DArticles.id == DStock.article_id)
            .where(*conditions)
            .order_by(ordering, DArticles.id)
            .offset(offset)
            .limit(self._pagination.page_size)
        ).all()
        families = session.execute(
            select(DFamilles.id, DFamilles.code_famille, DFamilles.nom_famille).order_by(
                DFamilles.nom_famille, DFamilles.code_famille
            )
        ).all()
        return {
            "page": PageResult(
                [
                    {
                        "id": row.id,
                        "code": row.code_article,
                        "designation": row.designation,
                        "type": row.type_article.value,
                        "trackStock": bool(row.suivi_stock),
                        "minimumStock": float(row.quantite_min_stock),
                        "stock": float(row.stock),
                        "familyId": row.famille_id or 0,
                        "familyCode": row.code_famille or "",
                        "family": row.nom_famille or "",
                        "vat": float(row.taux or 0),
                        "purchaseHt": float(row.prix_achat_ht),
                        "purchaseTtc": float(row.prix_achat_ttc),
                        "saleHt": float(row.prix_vente_ht),
                        "saleTtc": float(row.prix_vente_ttc),
                        "imageUrl": row.image_url or "",
                    }
                    for row in rows
                ],
                int(total),
            ),
            "families": [
                {"id": row.id, "code": row.code_famille, "name": row.nom_famille}
                for row in families
            ],
        }

    def _delete(self, article_ids: list[int]) -> int | str:
        try:
            return self._delete_records(article_ids)
        except IntegrityError:
            return "referenced"
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Article deletion failed")
            return "service_unavailable"

    @with_session()
    def _delete_records(self, article_ids: list[int], *, session: Session) -> int:
        existing_ids = list(
            session.scalars(select(DArticles.id).where(DArticles.id.in_(article_ids)))
        )
        if existing_ids:
            session.execute(delete(DArticles).where(DArticles.id.in_(existing_ids)))
        return len(existing_ids)
