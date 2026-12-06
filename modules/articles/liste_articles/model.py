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
        self._families: list[dict[str, Any]] = []
        self._worker: _Worker | None = None
        self._operation = ""
        self._closing = False

    @Property(list, notify=dataChanged)
    def records(self) -> list[dict[str, Any]]:
        return self._records

    @Property(list, notify=dataChanged)
    def families(self) -> list[dict[str, Any]]:
        return self._families

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Slot()
    def refresh(self) -> None:
        if self.busy or self._closing:
            return
        self._start("load", self._load)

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
        if operation == "load":
            if result is None:
                self.loadFailed.emit("service_unavailable")
                return
            self._records = result["records"]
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

    def _load(self) -> dict[str, list[dict[str, Any]]] | None:
        try:
            return self._query_data()
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Article catalogue loading failed")
            return None

    @with_session()
    def _query_data(self, *, session: Session) -> dict[str, list[dict[str, Any]]]:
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
            .order_by(DArticles.code_article)
        ).all()
        families = session.execute(
            select(DFamilles.id, DFamilles.code_famille, DFamilles.nom_famille).order_by(
                DFamilles.nom_famille, DFamilles.code_famille
            )
        ).all()
        return {
            "records": [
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
