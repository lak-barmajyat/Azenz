from __future__ import annotations

from collections.abc import Callable
from datetime import date, datetime
from decimal import Decimal
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
from sqlalchemy import select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_reglements import DReglements
from database.models.d_tiers import DTiers
from database.session import with_session
from services.logger import get_logger


class _LoadThread(QThread):
    def __init__(
        self, operation: Callable[[], list[dict[str, Any]] | None], parent: QObject
    ) -> None:
        super().__init__(parent)
        self._operation = operation
        self.records: list[dict[str, Any]] | None = None

    def run(self) -> None:
        self.records = self._operation()


class ReglementsModel(QObject):
    dataChanged = Signal()
    busyChanged = Signal()
    loadFailed = Signal(str)
    validationFailed = Signal(str)

    _MODE_LABELS = {
        "VIREMENT": "Virement Bancaire",
        "VIREMENT BANCAIRE": "Virement Bancaire",
        "CHEQUE": "Chèque",
        "TRAITE": "Traite",
        "ESPECES": "Espèces",
        "CARTE": "Carte Bancaire",
        "CARTE BANCAIRE": "Carte Bancaire",
    }
    _STATUS_LABELS = {
        "BROUILLON": ("Brouillon", "neutral"),
        "VALIDE": ("Validé", "success"),
        "IMPUTE_PARTIEL": ("Imputé partiellement", "warning"),
        "IMPUTE_TOTAL": ("Imputé totalement", "success"),
        "ANNULE": ("Annulé", "danger"),
        "IMPAYE": ("Impayé", "danger"),
    }

    def __init__(self, parent: QObject | None = None, *, preview: bool = False) -> None:
        super().__init__(parent)
        self._logger = get_logger(__name__)
        self._preview = preview
        self._closing = False
        self._worker: _LoadThread | None = None
        self._source: list[dict[str, Any]] = []
        self._records: list[dict[str, Any]] = []
        self._totals = {"total": 0.0, "affected": 0.0, "remaining": 0.0}
        self._counts = {"clients": 0, "suppliers": 0}
        self._filters: dict[str, Any] = {"category": "clients"}

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Property(list, notify=dataChanged)
    def records(self) -> list[dict[str, Any]]:
        return self._records

    @Property(dict, notify=dataChanged)
    def totals(self) -> dict[str, float]:
        return self._totals

    @Property(dict, notify=dataChanged)
    def counts(self) -> dict[str, int]:
        return self._counts

    @Slot()
    def refresh(self) -> None:
        if self._closing or self._worker is not None:
            return
        if self._preview:
            self._publish()
            return
        self._worker = _LoadThread(self._load, self)
        self._worker.finished.connect(self._complete)
        self.busyChanged.emit()
        self._worker.start()

    @Slot()
    def _complete(self) -> None:
        worker = self._worker
        if worker is None:
            return
        self._worker = None
        self.busyChanged.emit()
        if worker.records is None:
            self.loadFailed.emit("service_unavailable")
        else:
            self._source = worker.records
            self._publish()
        worker.deleteLater()

    @Slot()
    def shutdown(self) -> None:
        self._closing = True
        if self._worker is not None:
            self._worker.wait()
            self._complete()

    @Slot(str, str, str, str, str, str, str, str, str)
    def applyFilters(
        self,
        category: str,
        code: str,
        tier_code: str,
        tier: str,
        comment: str,
        mode: str,
        status: str,
        from_date: str,
        to_date: str,
    ) -> None:
        try:
            start = date.fromisoformat(from_date) if from_date else None
            end = date.fromisoformat(to_date) if to_date else None
        except ValueError:
            self.validationFailed.emit("invalid_date")
            return
        if start is not None and end is not None and start > end:
            self.validationFailed.emit("invalid_range")
            return
        self._filters = {
            "category": category,
            "code": code.strip().casefold(),
            "tierCode": tier_code.strip().casefold(),
            "tier": tier.strip().casefold(),
            "comment": comment.strip().casefold(),
            "mode": mode,
            "status": status,
            "from": start,
            "to": end,
        }
        self._publish()

    @Slot("QVariantList")
    def setPreviewRecords(self, records: list[dict[str, Any]]) -> None:
        self._source = [self._normalise_preview_record(record) for record in records]
        self._publish()

    def _normalise_preview_record(self, record: dict[str, Any]) -> dict[str, Any]:
        parsed_date = datetime.strptime(str(record["date"]), "%d/%m/%Y").date().isoformat()
        amount = Decimal(str(record.get("amount", 0)))
        affected = amount if record.get("affected") else Decimal(0)
        return {
            **record,
            "date": parsed_date,
            "amount": amount,
            "affectedAmount": affected,
            "remainingAmount": amount - affected,
        }

    def _publish(self) -> None:
        filters = self._filters
        rows = [row for row in self._source if self._matches(row, filters)]
        self._records = [
            {
                **row,
                "date": date.fromisoformat(row["date"]).strftime("%d/%m/%Y"),
                "amount": float(row["amount"]),
                "affectedAmount": float(row["affectedAmount"]),
                "remainingAmount": float(row["remainingAmount"]),
            }
            for row in rows
        ]
        self._totals = {
            "total": float(sum((row["amount"] for row in rows), Decimal(0))),
            "affected": float(sum((row["affectedAmount"] for row in rows), Decimal(0))),
            "remaining": float(sum((row["remainingAmount"] for row in rows), Decimal(0))),
        }
        self._counts = {
            "clients": sum(row["category"] == "clients" for row in self._source),
            "suppliers": sum(row["category"] == "fournisseurs" for row in self._source),
        }
        self.dataChanged.emit()

    @staticmethod
    def _matches(row: dict[str, Any], filters: dict[str, Any]) -> bool:
        payment_date = date.fromisoformat(row["date"])
        return (
            row["category"] == filters.get("category", "clients")
            and (not filters.get("code") or filters["code"] in row["code"].casefold())
            and (not filters.get("tierCode") or filters["tierCode"] in row["tierCode"].casefold())
            and (not filters.get("tier") or filters["tier"] in row["tier"].casefold())
            and (
                not filters.get("comment")
                or filters["comment"] in row["comment"].casefold()
                or filters["comment"] in row["reference"].casefold()
            )
            and (not filters.get("mode") or filters["mode"] == row["mode"])
            and (not filters.get("status") or filters["status"] == row["status"])
            and (filters.get("from") is None or payment_date >= filters["from"])
            and (filters.get("to") is None or payment_date <= filters["to"])
        )

    def _load(self) -> list[dict[str, Any]] | None:
        try:
            return self._load_records()
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Payment list query failed")
            return None

    @with_session()
    def _load_records(self, *, session: Session) -> list[dict[str, Any]]:
        rows = session.execute(
            select(
                DReglements.id,
                DReglements.code_reglement,
                DReglements.date_reglement,
                DReglements.description,
                DReglements.mode_reglement,
                DReglements.montant_total,
                DReglements.montant_affecte,
                DReglements.montant_restant,
                DReglements.reference_piece,
                DReglements.statut_reglement,
                DReglements.sens_reglement,
                DTiers.code_tiers,
                DTiers.raison_sociale,
                DTiers.type_tiers,
            )
            .join(DTiers, DReglements.tier_id == DTiers.id)
            .where(DTiers.type_tiers.in_(("CLIENT", "FOURNISSEUR")))
            .order_by(DReglements.date_reglement.desc(), DReglements.id.desc())
        ).all()
        records: list[dict[str, Any]] = []
        for row in rows:
            raw_mode = (row.mode_reglement or "").strip().upper()
            raw_status = getattr(row.statut_reglement, "value", row.statut_reglement)
            status, variant = self._STATUS_LABELS.get(
                str(raw_status), (str(raw_status).replace("_", " ").title(), "neutral")
            )
            records.append(
                {
                    "id": row.id,
                    "category": "fournisseurs"
                    if getattr(row.type_tiers, "value", row.type_tiers) == "FOURNISSEUR"
                    else "clients",
                    "code": row.code_reglement,
                    "tierCode": row.code_tiers,
                    "tier": f"{row.raison_sociale} ({row.code_tiers})",
                    "mode": self._MODE_LABELS.get(raw_mode, row.mode_reglement or ""),
                    "status": status,
                    "statusVariant": variant,
                    "date": row.date_reglement.date().isoformat(),
                    "amount": row.montant_total,
                    "affectedAmount": row.montant_affecte,
                    "remainingAmount": row.montant_restant,
                    "comment": row.description or "",
                    "reference": row.reference_piece or "",
                    "direction": getattr(row.sens_reglement, "value", row.sens_reglement),
                }
            )
        return records
