import tempfile
import unittest
from pathlib import Path

from services.list_printing import render_list_report


class ListPrintingTests(unittest.TestCase):
    columns = [
        {"key": "code", "title": "CODE DOC", "width": 120, "alignment": "left"},
        {"key": "date", "title": "DATE", "width": 90, "alignment": "center"},
        {"key": "total", "title": "TOTAL TTC", "width": 110, "alignment": "right"},
    ]

    def test_displayed_table_snapshot_is_rendered_to_pdf(self) -> None:
        rows = [
            {"code": "FA-002", "date": "02/12/2026", "total": "1 200,00 MAD"},
            {"code": "FA-001", "date": "01/12/2026", "total": "600,00 MAD"},
        ]
        with tempfile.TemporaryDirectory() as directory:
            path = render_list_report(
                Path(directory) / "ventes-liste.pdf", "Liste des ventes", self.columns, rows
            )
            content = path.read_bytes()
        self.assertTrue(content.startswith(b"%PDF-"))
        self.assertGreater(len(content), 1_000)

    def test_empty_table_still_creates_a_report(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            path = render_list_report(
                Path(directory) / "liste-vide.pdf", "Liste vide", self.columns, []
            )
            content = path.read_bytes()
        self.assertTrue(content.startswith(b"%PDF-"))

    def test_report_requires_displayed_columns(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            with self.assertRaises(ValueError):
                render_list_report(Path(directory) / "invalid.pdf", "Liste", [], [])


if __name__ == "__main__":
    unittest.main()
