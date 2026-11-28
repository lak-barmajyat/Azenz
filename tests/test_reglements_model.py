import unittest

from modules.reglements.model import ReglementsModel


class ReglementsModelTests(unittest.TestCase):
    def setUp(self) -> None:
        self.model = ReglementsModel(preview=True)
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
        self.assertEqual(self.model.totals, {"total": 100.0, "affected": 100.0, "remaining": 0.0})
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


if __name__ == "__main__":
    unittest.main()
