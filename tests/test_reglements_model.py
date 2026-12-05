import csv
import tempfile
import unittest
from decimal import Decimal
from pathlib import Path
from unittest.mock import MagicMock

from database.models.d_document_reglements import DDocumentReglements
from database.models.d_documents import DDocuments
from database.models.d_reglements import DReglements, DReglementsStatutReglement
from modules.reglements.liste_reglements.model import ListeReglementsModel
from modules.reglements.liste_reglements.printing import render_payments
from modules.reglements.nouveau_reglement.model import NouveauReglementModel


class ListeReglementsModelTests(unittest.TestCase):
    def setUp(self) -> None:
        self.model = ListeReglementsModel(preview=True)
        self.model.setPreviewRecords(
            [
                {
                    "id": 1,
                    "category": "clients",
                    "code": "REG-001",
                    "tierCode": "CL-001",
                    "tier": "Client Atlas",
                    "mode": "Virement Bancaire",
                    "status": "Imputé partiellement",
                    "statusVariant": "warning",
                    "date": "10/11/2026",
                    "amount": 100,
                    "comment": "Facture novembre",
                    "affected": True,
                },
                {
                    "id": 2,
                    "category": "fournisseurs",
                    "code": "REG-002",
                    "tierCode": "FR-001",
                    "tier": "Fournisseur Atlas",
                    "mode": "Chèque",
                    "status": "Brouillon",
                    "statusVariant": "neutral",
                    "date": "11/11/2026",
                    "amount": 250,
                    "comment": "Achat matière",
                    "affected": False,
                },
            ]
        )

    def tearDown(self) -> None:
        self.model.shutdown()

    def test_category_filter_and_totals(self) -> None:
        self.model.applyFilters("clients", "", "", "", "", "", "", "", "")
        self.assertEqual([row["id"] for row in self.model.records], [1])
        self.assertEqual(
            self.model.totals,
            {"total": 100.0, "affected": 100.0, "remaining": 0.0, "cancelled": 0.0},
        )
        self.assertEqual(self.model.counts, {"clients": 1, "suppliers": 1})

    def test_text_mode_status_and_date_filters(self) -> None:
        self.model.applyFilters(
            "fournisseurs",
            "002",
            "fr-",
            "atlas",
            "matière",
            "Chèque",
            "Brouillon",
            "2026-11-11",
            "2026-11-11",
        )
        self.assertEqual([row["id"] for row in self.model.records], [2])

    def test_invalid_date_range_keeps_existing_results(self) -> None:
        failures: list[str] = []
        self.model.validationFailed.connect(failures.append)
        self.model.applyFilters("clients", "", "", "", "", "", "", "2026-12-01", "2026-11-01")
        self.assertEqual(failures, ["invalid_range"])
        self.assertEqual(len(self.model.records), 1)

    def test_csv_export_contains_payment_balances(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = Path(directory) / "reglements.csv"
            ListeReglementsModel._write_csv(path, self.model.records)
            self.assertTrue(path.read_bytes().startswith(b"\xef\xbb\xbf"))
            with path.open(encoding="utf-8-sig", newline="") as exported:
                rows = list(csv.reader(exported, delimiter=";"))
        self.assertIn("Montant affecté", rows[0])
        self.assertEqual(rows[1][0], "REG-001")

    def test_payment_pdf_is_created(self) -> None:
        payment = {
            "code": "REG-001",
            "date": "2026-11-28",
            "tierCode": "CL-001",
            "tier": "Client Atlas",
            "mode": "Virement Bancaire",
            "status": "Imputé partiellement",
            "amount": Decimal("1000"),
            "affectedAmount": Decimal("600"),
            "remainingAmount": Decimal("400"),
            "reference": "VIR-42",
            "comment": "Règlement de la facture FA-001",
            "allocations": [
                {
                    "documentCode": "FA-001",
                    "documentType": "Facture",
                    "date": "2026-11-20",
                    "documentTotal": Decimal("1200"),
                    "amount": Decimal("600"),
                },
                {
                    "documentCode": "FA-002",
                    "documentType": "Facture",
                    "date": "2026-11-22",
                    "documentTotal": Decimal("500"),
                    "amount": Decimal("400"),
                },
            ],
        }
        with tempfile.TemporaryDirectory() as directory:
            path = render_payments(Path(directory) / "reglement.pdf", [payment])
            content = path.read_bytes()
        self.assertTrue(content.startswith(b"%PDF-"))
        self.assertGreater(len(content), 1_000)

    def test_cancellation_reverses_allocations_and_document_balance(self) -> None:
        payment = DReglements(
            id=1,
            code_reglement="REG-001",
            tier_id=1,
            date_reglement=None,
            sens_reglement="ENTREE",
            montant_total=Decimal("100"),
            montant_affecte=Decimal("60"),
            montant_restant=Decimal("40"),
            statut_reglement="IMPUTE_PARTIEL",
        )
        allocation = DDocumentReglements(
            id=1,
            document_id=10,
            reglement_id=1,
            montant_affecte=Decimal("60"),
            type_affectation="REGLEMENT",
        )
        document = DDocuments(
            id=10,
            type_document_id=1,
            code_document="FA-001",
            montant_net_ttc=Decimal("200"),
            montant_paye=Decimal("60"),
            montant_restant=Decimal("140"),
            status="VALIDE",
            date_document=None,
        )
        session = MagicMock()
        session.scalars.side_effect = [[payment], [allocation], [document]]

        count = ListeReglementsModel._cancel_payments.__wrapped__(self.model, [1], session=session)

        self.assertEqual(count, 1)
        self.assertEqual(payment.statut_reglement, DReglementsStatutReglement.ANNULE)
        self.assertEqual(payment.montant_affecte, Decimal("60"))
        self.assertEqual(payment.montant_restant, Decimal("40"))
        self.assertEqual(document.montant_paye, 0)
        self.assertEqual(document.montant_restant, Decimal("200"))
        session.execute.assert_not_called()

    def test_cancelled_payments_are_separated_from_active_totals(self) -> None:
        self.model.setPreviewRecords(
            [
                {
                    "id": 3,
                    "category": "clients",
                    "code": "REG-003",
                    "tierCode": "CL-001",
                    "tier": "Client Atlas",
                    "mode": "Chèque",
                    "status": "Annulé",
                    "statusVariant": "danger",
                    "date": "12/11/2026",
                    "amount": 75,
                    "comment": "Annulé",
                    "affected": True,
                }
            ]
        )
        self.model.applyFilters("clients", "", "", "", "", "", "", "", "")
        self.assertEqual(
            self.model.totals,
            {"total": 0.0, "affected": 0.0, "remaining": 0.0, "cancelled": 75.0},
        )

    def test_editor_derives_allocation_status(self) -> None:
        self.assertEqual(
            NouveauReglementModel._status("Brouillon", Decimal(0), Decimal(100)),
            DReglementsStatutReglement.BROUILLON,
        )
        self.assertEqual(
            NouveauReglementModel._status("Validé", Decimal(40), Decimal(100)),
            DReglementsStatutReglement.IMPUTE_PARTIEL,
        )
        self.assertEqual(
            NouveauReglementModel._status("Validé", Decimal(100), Decimal(100)),
            DReglementsStatutReglement.IMPUTE_TOTAL,
        )

    def test_allocation_schema_is_many_to_many(self) -> None:
        unique_indexes = {
            tuple(column.name for column in index.columns)
            for index in DDocumentReglements.__table__.indexes
            if index.unique
        }
        self.assertIn(("document_id", "reglement_id"), unique_indexes)
        self.assertNotIn(("document_id",), unique_indexes)
        self.assertNotIn(("reglement_id",), unique_indexes)


if __name__ == "__main__":
    unittest.main()
