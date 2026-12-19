import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


class NouveauContextMenuTests(unittest.TestCase):
    def source(self, relative_path: str) -> str:
        return (ROOT / relative_path).read_text(encoding="utf-8")

    def test_search_entry_table_emits_context_menu_without_selection(self) -> None:
        source = self.source("qml/components/SearchEntryTable.qml")
        self.assertIn("signal contextMenuRequested(var row, real x, real y)", source)
        self.assertIn("root.contextMenuRequested(existingRow.modelData", source)
        self.assertIn("else if (root.selectable)", source)

    def test_search_entry_table_double_click_starts_guarded_edit(self) -> None:
        source = self.source("qml/components/SearchEntryTable.qml")
        self.assertIn("function requestEdit(row)", source)
        self.assertIn("if (readOnly || !allowEdit || !row)", source)
        self.assertIn("onDoubleClicked: root.requestEdit(existingRow.modelData)", source)
        self.assertIn("onClicked: root.requestEdit(existingRow.modelData)", source)

    def test_entity_lists_mirror_toolbar_actions_in_the_row_menu(self) -> None:
        source = self.source("qml/components/EntityListBehavior.qml")
        self.assertIn("function onContextMenuRequested(record, x, y)", source)
        self.assertIn("id: rowMenu", source)
        for action in ("Nouveau", "Modifier", "Supprimer", "Actualiser"):
            self.assertIn(f'text: qsTr("{action}")', source)
        self.assertIn('root.requestAction("edit", [rowMenu.targetRecord])', source)
        self.assertIn('root.requestAction("delete", [rowMenu.targetRecord])', source)

    def test_stock_line_updates_keep_edited_values(self) -> None:
        source = self.source("modules/stockage/nouveau_document/NouveauDocument.qml")
        self.assertIn("Object.assign({}, record || {}, suggestion || {}, values || {})", source)

    def test_sales_and_purchase_lines_offer_basic_actions(self) -> None:
        for module in ("ventes", "achats"):
            source = self.source(f"modules/{module}/nouveau_doc/NouveauDoc.qml")
            self.assertIn("function onContextMenuRequested(line, x, y)", source)
            self.assertIn("id: lineMenu", source)
            self.assertIn('text: qsTr("Modifier")', source)
            self.assertIn('text: qsTr("Dupliquer")', source)
            self.assertIn('text: qsTr("Supprimer")', source)

    def test_stock_lines_offer_basic_actions(self) -> None:
        source = self.source("modules/stockage/nouveau_document/NouveauDocument.qml")
        self.assertIn("function onContextMenuRequested(record, x, y)", source)
        self.assertIn("id: lineMenu", source)
        self.assertIn("root.grid.beginEdit(lineMenu.targetRecord)", source)
        self.assertIn("root.duplicateLine(lineMenu.targetRecord)", source)
        self.assertIn("root.removeLine(lineMenu.targetRecord)", source)

    def test_payment_allocations_offer_open_and_remove_actions(self) -> None:
        source = self.source("modules/reglements/nouveau_reglement/NouveauReglement.qml")
        self.assertIn("function onContextMenuRequested(document, x, y)", source)
        self.assertIn("id: allocationMenu", source)
        self.assertIn('text: qsTr("Ouvrir le document")', source)
        self.assertIn('text: qsTr("Retirer l’affectation")', source)


if __name__ == "__main__":
    unittest.main()
