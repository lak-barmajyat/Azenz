import os
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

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
import "../modules/reglements"

ReglementEditor {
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


if __name__ == "__main__":
    unittest.main()
