import unittest
from datetime import datetime
from decimal import Decimal
from types import SimpleNamespace

from modules.achats.liste_achats.model import ListeAchatsModel
from modules.ventes.liste_ventes.model import ListeVentesModel


class DocumentListSerializationTests(unittest.TestCase):
    @staticmethod
    def row() -> SimpleNamespace:
        return SimpleNamespace(
            id=17,
            code_tiers="T001",
            raison_sociale="Atlas",
            code_document="DOC-001",
            nom_type_document="Facture",
            date_document=datetime(2026, 12, 20, 12, 30),
            montant_ht=Decimal("1234.50"),
            montant_tva=Decimal("246.90"),
            montant_ttc=Decimal("1481.40"),
        )

    def assert_qml_safe_amounts(self, record: dict[str, object]) -> None:
        self.assertEqual(record["ht"], 1234.5)
        self.assertEqual(record["vat"], 246.9)
        self.assertEqual(record["ttc"], 1481.4)
        for key in ("ht", "vat", "ttc"):
            self.assertIsInstance(record[key], float)

    def test_sales_rows_convert_decimal_amounts_for_qml(self) -> None:
        self.assert_qml_safe_amounts(ListeVentesModel._serialize_row(self.row()))

    def test_purchase_rows_convert_decimal_amounts_for_qml(self) -> None:
        self.assert_qml_safe_amounts(ListeAchatsModel._serialize_row(self.row()))


if __name__ == "__main__":
    unittest.main()
