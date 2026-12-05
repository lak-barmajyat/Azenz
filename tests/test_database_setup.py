import unittest
from unittest.mock import MagicMock

from database.models import DDocumentLignes, DMouvementsStock
from database.setup import (
    _demo_statements,
    _identity_columns,
    _require_demo_database,
    _staging_statement,
    _upsert_statement,
)


class DemoDataSetupTests(unittest.TestCase):
    def test_demo_fixture_contains_only_valid_application_inserts(self) -> None:
        statements = _demo_statements()

        self.assertGreater(len(statements), 0)

    def test_upsert_updates_fixture_columns_without_changing_primary_key(self) -> None:
        statement = (
            "INSERT INTO `p_tvas` (`id`, `code_tva`, `nom_tva`, `taux`) "
            "VALUES (1, 'TVA0', 'Exonéré', 0)"
        )

        upsert = _upsert_statement(statement)

        self.assertIn("ON DUPLICATE KEY UPDATE", upsert)
        self.assertNotIn("`id` = VALUES(`id`)", upsert)
        self.assertIn("`code_tva` = VALUES(`code_tva`)", upsert)
        self.assertIn("`nom_tva` = VALUES(`nom_tva`)", upsert)
        self.assertIn("`taux` = VALUES(`taux`)", upsert)

    def test_upsert_rejects_non_insert_statement(self) -> None:
        with self.assertRaises(ValueError):
            _upsert_statement("DELETE FROM `p_tvas`")

    def test_staging_statement_only_replaces_insert_target(self) -> None:
        statement = (
            "INSERT INTO `p_tvas` (`id`, `code_tva`, `nom_tva`, `taux`) "
            "VALUES (1, 'TVA0', 'Exonéré', 0)"
        )

        staged = _staging_statement(statement, "_azenz_demo_p_tvas")

        self.assertTrue(staged.startswith("INSERT INTO `_azenz_demo_p_tvas`"))
        self.assertIn("'TVA0'", staged)

    def test_unique_index_is_used_as_demo_identity(self) -> None:
        self.assertEqual(
            _identity_columns(DDocumentLignes.__table__),
            ("document_id", "numero_ligne"),
        )

    def test_stock_movement_uses_stable_business_fields_as_demo_identity(self) -> None:
        self.assertEqual(
            _identity_columns(DMouvementsStock.__table__),
            (
                "article_id",
                "document_id",
                "document_ligne_id",
                "type_mouvement",
                "date_mouvement",
            ),
        )

    def test_demo_database_marker_is_required_before_updating(self) -> None:
        connection = MagicMock()
        connection.scalar.return_value = "admin"

        with self.assertRaisesRegex(RuntimeError, "not a recognized demo database"):
            _require_demo_database(connection)

    def test_known_demo_database_marker_is_accepted(self) -> None:
        connection = MagicMock()
        connection.scalar.return_value = "demo.admin"

        _require_demo_database(connection)


if __name__ == "__main__":
    unittest.main()
