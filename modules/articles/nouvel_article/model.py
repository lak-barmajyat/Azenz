from __future__ import annotations

from collections.abc import Callable
from decimal import Decimal, InvalidOperation
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import select
from sqlalchemy.exc import IntegrityError, SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_articles import DArticles, DArticlesTypeArticle
from database.models.d_familles import DFamilles
from database.models.p_tvas import PTvas
from database.session import with_session
from services.base_model import BaseModel
from services.logger import get_logger
from services.user_session import UserSession


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class NouvelArticleModel(BaseModel):
    familiesChanged = Signal()
    busyChanged = Signal()
    lookupsFailed = Signal(str)
    validationFailed = Signal(str)
    articleSaved = Signal(int)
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
            form_id="article",
            form_title="Article",
            form_page="articles/new",
        )
        self._logger = get_logger(__name__)
        self._user_session = user_session
        self._families: list[dict[str, Any]] = []
        self._worker: _Worker | None = None
        self._operation = ""
        self._closing = False

    @Property(list, notify=familiesChanged)
    def families(self) -> list[dict[str, Any]]:
        return self._families

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Slot()
    def loadFamilies(self) -> None:
        if self.busy or self._closing:
            return
        self._start("families", self._load_families)

    @Slot("QVariantMap")
    def saveArticle(self, article: dict[str, Any]) -> None:
        if self.busy or self._closing:
            return
        normalized = self._normalize(article)
        if isinstance(normalized, str):
            self.validationFailed.emit(normalized)
            self.reportSaveFailure()
            return
        self.updateDraft(article)
        self._start("save", lambda: self._save(normalized))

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
        if operation == "families":
            if result is None:
                self.lookupsFailed.emit("service_unavailable")
            else:
                self._families = result
                self.familiesChanged.emit()
            return
        if isinstance(result, int):
            self.acceptCurrentDraft()
            self.articleSaved.emit(result)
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
    def _normalize(article: dict[str, Any]) -> dict[str, Any] | str:
        code = str(article.get("code") or "").strip()
        designation = str(article.get("designation") or "").strip()
        if not code or not designation:
            return "required_fields"
        try:
            article_type = DArticlesTypeArticle(str(article.get("type") or ""))
        except ValueError:
            return "invalid_type"
        try:
            values = {
                key: Decimal(str(article.get(key) or 0))
                for key in ("minimumStock", "vat", "purchaseHt", "purchaseTtc", "saleHt", "saleTtc")
            }
        except (InvalidOperation, ValueError):
            return "invalid_number"
        if any(value < 0 for value in values.values()):
            return "negative_value"
        return {
            "id": int(article.get("id") or 0),
            "code": code,
            "designation": designation,
            "familyId": int(article.get("familyId") or 0),
            "type": article_type,
            "trackStock": bool(article.get("trackStock", True)),
            "minimumStock": values["minimumStock"],
            "vat": values["vat"],
            "purchaseHt": values["purchaseHt"],
            "purchaseTtc": values["purchaseTtc"],
            "saleHt": values["saleHt"],
            "saleTtc": values["saleTtc"],
            "imageUrl": str(article.get("imageUrl") or "").strip() or None,
        }

    def _load_families(self) -> list[dict[str, Any]] | None:
        try:
            return self._query_families()
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Article family lookup failed")
            return None

    @with_session()
    def _query_families(self, *, session: Session) -> list[dict[str, Any]]:
        rows = session.execute(
            select(DFamilles.id, DFamilles.nom_famille).order_by(
                DFamilles.nom_famille, DFamilles.code_famille
            )
        ).all()
        return [{"text": row.nom_famille, "value": row.id} for row in rows]

    def _save(self, article: dict[str, Any]) -> int | str:
        try:
            return self._save_record(article)
        except IntegrityError:
            return "duplicate_code"
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Article save failed")
            return "service_unavailable"

    @with_session()
    def _save_record(self, article: dict[str, Any], *, session: Session) -> int | str:
        family_id = article["familyId"] or None
        if family_id is not None and session.get(DFamilles, family_id) is None:
            return "invalid_family"
        tva_id = session.scalar(select(PTvas.id).where(PTvas.taux == article["vat"]))
        if tva_id is None:
            return "invalid_vat"
        article_id = article["id"]
        record = session.get(DArticles, article_id) if article_id else None
        if article_id and record is None:
            return "not_found"
        if record is None:
            record = DArticles(
                code_article=article["code"],
                designation=article["designation"],
                type_article=article["type"],
                cree_par=self._user_session.user_id if self._user_session else None,
            )
            session.add(record)
        record.code_article = article["code"]
        record.designation = article["designation"]
        record.famille_id = family_id
        record.type_article = article["type"]
        record.suivi_stock = int(article["trackStock"])
        record.quantite_min_stock = article["minimumStock"]
        record.tva_id = tva_id
        record.prix_achat_ht = article["purchaseHt"]
        record.prix_achat_ttc = article["purchaseTtc"]
        record.prix_vente_ht = article["saleHt"]
        record.prix_vente_ttc = article["saleTtc"]
        record.image_url = article["imageUrl"]
        session.flush()
        return int(record.id)
