import os
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QMetaObject, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

from modules.reglements.nouveau_reglement.model import NouveauReglementModel

ROOT = Path(__file__).resolve().parents[1]


class ReglementEditorQmlTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def test_displayed_remainder_is_accepted_and_clamped_to_raw_balance(self) -> None:
        engine = QQmlEngine()
        engine.addImportPath(str(ROOT / "qml"))
        component = QQmlComponent(engine)
        component.setData(
            b"""
import QtQuick
import "../modules/reglements/nouveau_reglement"

NouveauReglement {
    property bool displayedRemainderAccepted:
        !exceedsCurrencyBalance("1\xe2\x80\xaf308,25", 1308.249999)
    property bool extraCentRejected:
        exceedsCurrencyBalance("1\xe2\x80\xaf308,26", 1308.249999)
    property real storedAllocation:
        boundedAllocation("1\xe2\x80\xaf308,25", 1308.249999, 5000)
}
""",
            QUrl.fromLocalFile(str(ROOT / "tests" / "ReglementEditorHarness.qml")),
        )
        editor = component.create()
        self.addCleanup(engine.deleteLater)
        self.assertIsNotNone(editor, [error.toString() for error in component.errors()])
        self.assertTrue(editor.property("displayedRemainderAccepted"))
        self.assertTrue(editor.property("extraCentRejected"))
        self.assertAlmostEqual(editor.property("storedAllocation"), 1308.249999, places=6)

    def test_dirty_state_requires_a_real_draft_change(self) -> None:
        engine = QQmlEngine()
        engine.addImportPath(str(ROOT / "qml"))
        model = NouveauReglementModel()
        self.addCleanup(model.shutdown)
        engine.rootContext().setContextProperty("nouveauReglementModel", model)
        component = QQmlComponent(engine)
        component.setData(
            b"""
import QtQuick
import "../modules/reglements/nouveau_reglement"

NouveauReglement {
    property bool noOpStayedClean: false
    property bool actualChangeBecameDirty: false
    property bool revertBecameClean: false
    property bool secondDocumentStayedClean: false
    property bool cleanDraftDisabledSave: false
    property bool changedDraftEnabledSave: false
    property bool revertedDraftDisabledSave: false

    function runDirtyScenario() {
        loadingFields = true;
        codeField.text = "REG-2026-0001";
        dateField.value = new Date(2026, 11, 5);
        dateField.hasValue = true;
        amountField.text = "100,00";
        loadingFields = false;
        captureDraftBaseline();
        cleanDraftDisabledSave = !saveButton.enabled;

        dateField.dateEdited(dateField.value);
        noOpStayedClean = !hasUnsavedChanges();

        amountField.text = "101,00";
        actualChangeBecameDirty = hasUnsavedChanges();
        changedDraftEnabledSave = saveButton.enabled;

        amountField.text = "100,00";
        revertBecameClean = !hasUnsavedChanges();
        revertedDraftDisabledSave = !saveButton.enabled;

        loadingFields = true;
        codeField.text = "REG-2026-0002";
        dateField.value = new Date(2026, 11, 6);
        amountField.text = "250,00";
        loadingFields = false;
        captureDraftBaseline();
        dateField.dateEdited(dateField.value);
        secondDocumentStayedClean = !hasUnsavedChanges();
    }
}
""",
            QUrl.fromLocalFile(str(ROOT / "tests" / "ReglementEditorDirtyHarness.qml")),
        )
        editor = component.create()
        self.addCleanup(engine.deleteLater)
        self.assertIsNotNone(editor, [error.toString() for error in component.errors()])

        QMetaObject.invokeMethod(editor, "runDirtyScenario")

        self.assertTrue(editor.property("noOpStayedClean"))
        self.assertTrue(editor.property("actualChangeBecameDirty"))
        self.assertTrue(editor.property("revertBecameClean"))
        self.assertTrue(editor.property("secondDocumentStayedClean"))
        self.assertTrue(editor.property("cleanDraftDisabledSave"))
        self.assertTrue(editor.property("changedDraftEnabledSave"))
        self.assertTrue(editor.property("revertedDraftDisabledSave"))


if __name__ == "__main__":
    unittest.main()
