from __future__ import annotations

import csv
from collections.abc import Callable
from datetime import date, datetime
from decimal import Decimal
from pathlib import Path
from typing import Any

from PySide6.QtCore import Property, QObject, QThread, QUrl, Signal, Slot
from PySide6.QtGui import QDesktopServices
from sqlalchemy import case, func, or_, select
from sqlalchemy.exc import SQLAlchemyError
from sqlalchemy.orm import Session

from database.models.d_document_reglements import DDocumentReglements
from database.models.d_documents import DDocuments
from database.models.d_reglements import DReglements, DReglementsStatutReglement
from database.models.d_tiers import DTiers
from database.models.p_types_documents import PTypesDocuments
from database.session import with_session
from modules.reglements.liste_reglements.printing import render_payments
from services.list_pagination import ListPagination, PageResult
from services.list_printing import render_list_report
from services.logger import get_logger
from services.paths import app_data_dir


class _Worker(QThread):
    def __init__(self, operation: Callable[[], Any], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation
        self.result: Any = None

    def run(self) -> None:
        self.result = self._operation()


class ListeReglementsModel(QObject):
    dataChanged = Signal()
    busyChanged = Signal()
    loadFailed = Signal(str)
    validationFailed = Signal(str)
    cancellationCompleted = Signal(int)
    cancellationFailed = Signal(str)
    exportCompleted = Signal(str)
    exportFailed = Signal(str)
    printCompleted = Signal(str)
    printFailed = Signal(str)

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
        self._worker: _Worker | None = None
        self._operation = ""
        self._reload_pending = False
        self._source: list[dict[str, Any]] = []
        self._records: list[dict[str, Any]] = []
        self._pagination = ListPagination()
        self._totals = {"total": 0.0, "affected": 0.0, "remaining": 0.0, "cancelled": 0.0}
        self._counts = {"clients": 0, "suppliers": 0}
        self._filters: dict[str, Any] = {"category": "clients"}
        self._sort_key = "date"
        self._sort_direction = "desc"

    @Property(bool, notify=busyChanged)
    def busy(self) -> bool:
        return self._worker is not None

    @Property(list, notify=dataChanged)
    def records(self) -> list[dict[str, Any]]:
        return self._records

    @Property(int, notify=dataChanged)
    def totalCount(self) -> int:
        return self._pagination.total_count if not self._preview else len(self._records)

    @Property(dict, notify=dataChanged)
    def totals(self) -> dict[str, float]:
        return self._totals

    @Property(dict, notify=dataChanged)
    def counts(self) -> dict[str, int]:
        return self._counts

    @Slot()
    def refresh(self) -> None:
        if self._closing:
            return
        if self._worker is not None:
            self._reload_pending = True
            self._pagination.reset()
            self._records = []
            self.dataChanged.emit()
            return
        if self._preview:
            self._publish()
            return
        self._pagination.reset()
        self._records = []
        self.dataChanged.emit()
        self._start("load", lambda: self._load_page(0))

    @Slot()
    def loadMore(self) -> None:
        if self._closing or self._preview or self.busy or not self._pagination.has_more:
            return
        self._start("append", lambda: self._load_page(self._pagination.offset))

    @Slot(str, str)
    def setSort(self, key: str, direction: str) -> None:
        allowed = {"code", "tier", "mode", "date", "amount", "documents", "comment"}
        if key not in allowed or direction not in {"asc", "desc"}:
            return
        if (key, direction) == (self._sort_key, self._sort_direction):
            return
        self._sort_key, self._sort_direction = key, direction
        self.refresh()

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
        if self._reload_pending and operation in {"load", "append"}:
            self._reload_pending = False
            self.refresh()
            return
        if operation in {"load", "append"}:
            if not isinstance(result, dict):
                self.loadFailed.emit("service_unavailable")
            else:
                page = result["page"]
                if operation == "append":
                    self._pagination.append(page)
                else:
                    self._pagination.replace(page)
                self._records = self._pagination.records
                self._totals = result["totals"]
                self._counts = result["counts"]
                self.dataChanged.emit()
        elif operation == "cancel":
            if isinstance(result, int):
                self.cancellationCompleted.emit(result)
                if not self._closing:
                    self.refresh()
            else:
                self.cancellationFailed.emit(str(result or "service_unavailable"))
        elif operation == "print":
            if not isinstance(result, str) or result in {"not_found", "service_unavailable"}:
                self.printFailed.emit(str(result or "service_unavailable"))
            elif not QDesktopServices.openUrl(QUrl.fromLocalFile(result)):
                self.printFailed.emit("open_failed")
            else:
                self.printCompleted.emit(result)

    @Slot()
    def shutdown(self) -> None:
        self._closing = True
        if self._worker is not None:
            self._worker.wait()
            self._complete()

    @Slot("QVariantList")
    def cancelPayments(self, payment_ids: list[int]) -> None:
        ids = sorted({int(value) for value in payment_ids if int(value) > 0})
        if not ids or self.busy or self._closing:
            return
        if self._preview:
            self.cancellationFailed.emit("preview_only")
            return
        self._start("cancel", lambda: self._cancel(ids))

    @Slot(QUrl, "QVariantList")
    def exportCsv(self, destination: QUrl, records: list[dict[str, Any]]) -> None:
        if destination.isEmpty() or not destination.isLocalFile():
            self.exportFailed.emit("invalid_destination")
            return
        path = Path(destination.toLocalFile())
        if path.suffix.casefold() != ".csv":
            path = path.with_suffix(".csv")
        try:
            self._write_csv(path, records)
        except (OSError, ValueError):
            self._logger.exception("Payment list export failed")
            self.exportFailed.emit("write_failed")
            return
        self.exportCompleted.emit(str(path))

    @staticmethod
    def _write_csv(path: Path, records: list[dict[str, Any]]) -> None:
        columns = (
            ("code", "Code règlement"),
            ("tierCode", "Code tiers"),
            ("tier", "Tiers"),
            ("mode", "Mode de règlement"),
            ("status", "Statut"),
            ("date", "Date"),
            ("amount", "Montant total"),
            ("affectedAmount", "Montant affecté"),
            ("remainingAmount", "Montant restant"),
            ("documents", "Documents affectés"),
            ("reference", "Référence"),
            ("comment", "Description"),
        )
        with path.open("w", encoding="utf-8-sig", newline="") as output:
            writer = csv.writer(output, delimiter=";")
            writer.writerow([title for _, title in columns])
            for record in records:
                writer.writerow([record.get(key, "") for key, _ in columns])

    @Slot("QVariantList")
    def printPayments(self, payment_ids: list[int]) -> None:
        ids = sorted({int(value) for value in payment_ids if int(value) > 0})
        if not ids or self.busy or self._closing:
            return
        if self._preview:
            self.printFailed.emit("preview_only")
            return
        timestamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        destination = app_data_dir() / "prints" / f"reglements-{timestamp}.pdf"
        self._start("print", lambda: self._create_printout(ids, destination))

    @Slot("QVariantList", "QVariantList")
    def printTable(self, columns: list[dict[str, Any]], records: list[dict[str, Any]]) -> None:
        if self.busy or self._closing:
            return
        if self._preview:
            self.printFailed.emit("preview_only")
            return
        timestamp = datetime.now().strftime("%Y%m%d-%H%M%S-%f")
        destination = app_data_dir() / "prints" / f"reglements-liste-{timestamp}.pdf"
        self._start("print", lambda: self._create_table_printout(columns, records, destination))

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
        filters = {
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
        if filters == self._filters:
            return
        self._filters = filters
        if self._preview:
            self._publish()
        else:
            self.refresh()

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
        active_rows = [row for row in rows if row["status"] != "Annulé"]
        cancelled_rows = [row for row in rows if row["status"] == "Annulé"]
        self._totals = {
            "total": float(sum((row["amount"] for row in active_rows), Decimal(0))),
            "affected": float(sum((row["affectedAmount"] for row in active_rows), Decimal(0))),
            "remaining": float(sum((row["remainingAmount"] for row in active_rows), Decimal(0))),
            "cancelled": float(sum((row["amount"] for row in cancelled_rows), Decimal(0))),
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

    def _load_page(self, offset: int) -> dict[str, Any] | None:
        try:
            return self._load_records(offset)
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Payment list query failed")
            return None

    @with_session()
    def _load_records(self, offset: int = 0, *, session: Session) -> dict[str, Any]:
        filters = self._filters
        tier_type = "FOURNISSEUR" if filters.get("category") == "fournisseurs" else "CLIENT"
        conditions = [DTiers.type_tiers == tier_type]
        if filters.get("code"):
            conditions.append(DReglements.code_reglement.ilike(f"%{filters['code']}%"))
        if filters.get("tierCode"):
            conditions.append(DTiers.code_tiers.ilike(f"%{filters['tierCode']}%"))
        if filters.get("tier"):
            conditions.append(DTiers.raison_sociale.ilike(f"%{filters['tier']}%"))
        if filters.get("comment"):
            value = f"%{filters['comment']}%"
            conditions.append(
                or_(DReglements.description.ilike(value), DReglements.reference_piece.ilike(value))
            )
        if filters.get("mode"):
            reverse_modes = {label: raw for raw, label in self._MODE_LABELS.items()}
            conditions.append(
                DReglements.mode_reglement == reverse_modes.get(filters["mode"], filters["mode"])
            )
        if filters.get("status"):
            reverse_statuses = {label: raw for raw, (label, _) in self._STATUS_LABELS.items()}
            conditions.append(
                DReglements.statut_reglement
                == reverse_statuses.get(filters["status"], filters["status"])
            )
        if filters.get("from"):
            conditions.append(DReglements.date_reglement >= filters["from"])
        if filters.get("to"):
            conditions.append(
                DReglements.date_reglement <= datetime.combine(filters["to"], datetime.max.time())
            )
        first_document = (
            select(func.min(DDocuments.code_document))
            .join(DDocumentReglements, DDocumentReglements.document_id == DDocuments.id)
            .where(DDocumentReglements.reglement_id == DReglements.id)
            .correlate(DReglements)
            .scalar_subquery()
        )
        sort_columns = {
            "code": DReglements.code_reglement,
            "tier": DTiers.raison_sociale,
            "mode": DReglements.mode_reglement,
            "date": DReglements.date_reglement,
            "amount": DReglements.montant_total,
            "documents": first_document,
            "comment": DReglements.description,
        }
        sort_column = sort_columns[self._sort_key]
        ordering = sort_column.desc() if self._sort_direction == "desc" else sort_column.asc()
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
            .where(*conditions)
            .order_by(ordering, DReglements.id.desc())
            .offset(offset)
            .limit(self._pagination.page_size)
        ).all()
        total = (
            session.scalar(
                select(func.count()).select_from(DReglements).join(DTiers).where(*conditions)
            )
            or 0
        )
        payment_ids = [row.id for row in rows]
        document_rows = session.execute(
            select(
                DDocumentReglements.reglement_id,
                DDocuments.code_document,
            )
            .join(DDocuments, DDocumentReglements.document_id == DDocuments.id)
            .where(DDocumentReglements.reglement_id.in_(payment_ids))
            .order_by(DDocumentReglements.reglement_id, DDocuments.code_document)
        ).all()
        documents_by_payment: dict[int, list[str]] = {}
        for document_row in document_rows:
            documents_by_payment.setdefault(int(document_row.reglement_id), []).append(
                document_row.code_document
            )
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
                    "documents": ", ".join(documents_by_payment.get(int(row.id), [])),
                    "allocationCount": len(documents_by_payment.get(int(row.id), [])),
                }
            )
        active_condition = DReglements.statut_reglement != DReglementsStatutReglement.ANNULE
        totals = session.execute(
            select(
                func.coalesce(
                    func.sum(case((active_condition, DReglements.montant_total), else_=0)), 0
                ),
                func.coalesce(
                    func.sum(case((active_condition, DReglements.montant_affecte), else_=0)), 0
                ),
                func.coalesce(
                    func.sum(case((active_condition, DReglements.montant_restant), else_=0)), 0
                ),
                func.coalesce(
                    func.sum(case((~active_condition, DReglements.montant_total), else_=0)), 0
                ),
            )
            .join(DTiers)
            .where(*conditions)
        ).one()
        count_rows = session.execute(
            select(DTiers.type_tiers, func.count())
            .select_from(DReglements)
            .join(DTiers)
            .where(DTiers.type_tiers.in_(("CLIENT", "FOURNISSEUR")))
            .group_by(DTiers.type_tiers)
        ).all()
        counts = {"clients": 0, "suppliers": 0}
        for raw_type, count in count_rows:
            key = (
                "suppliers" if getattr(raw_type, "value", raw_type) == "FOURNISSEUR" else "clients"
            )
            counts[key] = int(count)
        return {
            "page": PageResult(records, int(total)),
            "totals": {
                "total": float(totals[0]),
                "affected": float(totals[1]),
                "remaining": float(totals[2]),
                "cancelled": float(totals[3]),
            },
            "counts": counts,
        }

    def _cancel(self, payment_ids: list[int]) -> int | str:
        try:
            return self._cancel_payments(payment_ids)
        except ValueError as error:
            return str(error)
        except (SQLAlchemyError, RuntimeError):
            self._logger.exception("Payment cancellation failed")
            return "service_unavailable"

    @with_session()
    def _cancel_payments(self, payment_ids: list[int], *, session: Session) -> int:
        payments = list(
            session.scalars(
                select(DReglements)
                .where(DReglements.id.in_(payment_ids))
                .order_by(DReglements.id)
                .with_for_update()
            )
        )
        if len(payments) != len(payment_ids):
            raise ValueError("invalid_payment")
        if any(
            getattr(payment.statut_reglement, "value", payment.statut_reglement) == "ANNULE"
            for payment in payments
        ):
            raise ValueError("already_cancelled")

        allocations = list(
            session.scalars(
                select(DDocumentReglements)
                .where(DDocumentReglements.reglement_id.in_(payment_ids))
                .order_by(DDocumentReglements.document_id, DDocumentReglements.id)
                .with_for_update()
            )
        )
        document_ids = sorted({allocation.document_id for allocation in allocations})
        documents = {
            document.id: document
            for document in session.scalars(
                select(DDocuments)
                .where(DDocuments.id.in_(document_ids))
                .order_by(DDocuments.id)
                .with_for_update()
            )
        }
        reversals: dict[int, Decimal] = {}
        for allocation in allocations:
            reversals[allocation.document_id] = reversals.get(
                allocation.document_id, Decimal(0)
            ) + Decimal(allocation.montant_affecte)
        for document_id, amount in reversals.items():
            document = documents.get(document_id)
            if document is None or document.montant_paye < amount:
                raise ValueError("invalid_balance")
            document.montant_paye -= amount
            document.montant_restant = document.montant_net_ttc - document.montant_paye

        for payment in payments:
            payment.statut_reglement = DReglementsStatutReglement.ANNULE
        return len(payments)

    def _create_printout(self, payment_ids: list[int], destination: Path) -> str:
        try:
            payments = self._load_print_payments(payment_ids)
            if not payments:
                return "not_found"
            render_payments(destination, payments)
            return str(destination)
        except (
            ArithmeticError,
            KeyError,
            OSError,
            RuntimeError,
            SQLAlchemyError,
            TypeError,
            ValueError,
        ):
            destination.unlink(missing_ok=True)
            self._logger.exception("Payment PDF generation failed")
            return "service_unavailable"

    def _create_table_printout(
        self,
        columns: list[dict[str, Any]],
        records: list[dict[str, Any]],
        destination: Path,
    ) -> str:
        try:
            render_list_report(destination, "Liste des règlements", columns, records)
            return str(destination)
        except (OSError, RuntimeError, TypeError, ValueError):
            destination.unlink(missing_ok=True)
            self._logger.exception("Payment list PDF generation failed")
            return "service_unavailable"

    @with_session()
    def _load_print_payments(
        self, payment_ids: list[int], *, session: Session
    ) -> list[dict[str, Any]]:
        rows = session.execute(
            select(DReglements, DTiers)
            .join(DTiers, DReglements.tier_id == DTiers.id)
            .where(DReglements.id.in_(payment_ids))
            .order_by(DReglements.date_reglement, DReglements.id)
        ).all()
        allocation_rows = session.execute(
            select(
                DDocumentReglements.reglement_id,
                DDocumentReglements.montant_affecte,
                DDocuments.code_document,
                DDocuments.date_document,
                DDocuments.montant_net_ttc,
                PTypesDocuments.nom_type_document,
            )
            .join(DDocuments, DDocumentReglements.document_id == DDocuments.id)
            .join(PTypesDocuments, DDocuments.type_document_id == PTypesDocuments.id)
            .where(DDocumentReglements.reglement_id.in_(payment_ids))
            .order_by(DDocumentReglements.reglement_id, DDocuments.date_document)
        ).all()
        allocations_by_payment: dict[int, list[dict[str, Any]]] = {}
        for allocation in allocation_rows:
            allocations_by_payment.setdefault(int(allocation.reglement_id), []).append(
                {
                    "documentCode": allocation.code_document,
                    "documentType": allocation.nom_type_document,
                    "date": allocation.date_document,
                    "documentTotal": allocation.montant_net_ttc,
                    "amount": allocation.montant_affecte,
                }
            )
        return [
            {
                "code": payment.code_reglement,
                "date": payment.date_reglement,
                "tierCode": tier.code_tiers,
                "tier": tier.raison_sociale,
                "mode": self._MODE_LABELS.get(
                    (payment.mode_reglement or "").upper(), payment.mode_reglement or ""
                ),
                "status": self._STATUS_LABELS.get(
                    str(getattr(payment.statut_reglement, "value", payment.statut_reglement)),
                    (str(payment.statut_reglement), "neutral"),
                )[0],
                "amount": payment.montant_total,
                "affectedAmount": payment.montant_affecte,
                "remainingAmount": payment.montant_restant,
                "reference": payment.reference_piece or "",
                "comment": payment.description or "",
                "allocations": allocations_by_payment.get(int(payment.id), []),
            }
            for payment, tier in rows
        ]
