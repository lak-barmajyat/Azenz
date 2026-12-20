import os
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import Q_ARG, QMetaObject, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

from services.base_model import BaseModel

ROOT = Path(__file__).resolve().parents[1]


class DirtyFormBindingTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def test_field_changes_and_reverts_are_forwarded_to_base_model(self) -> None:
        engine = QQmlEngine()
        engine.addImportPath(str(ROOT / "qml"))
        model = BaseModel(form_id="test", form_title="Test")
        engine.rootContext().setContextProperty("testModel", model)
        component = QQmlComponent(engine)
        component.setData(
            b"""
import QtQuick
import "../qml/components"

Item {
    TextInput { id: field; text: "Atlas" }
    DirtyFormBinding {
        id: binding
        backend: testModel
        collectDraft: function() { return {name: field.text.trim()}; }
    }
    function capture() { binding.captureBaseline(); }
    function change(value) { field.text = value; }
}
""",
            QUrl.fromLocalFile(str(ROOT / "tests" / "DirtyFormBindingHarness.qml")),
        )
        editor = component.create()
        self.addCleanup(engine.deleteLater)
        self.assertIsNotNone(editor, [error.toString() for error in component.errors()])

        QMetaObject.invokeMethod(editor, "capture")
        QMetaObject.invokeMethod(
            editor, "change", Qt.ConnectionType.DirectConnection, Q_ARG("QVariant", "Azenz")
        )
        self.app.processEvents()
        self.assertTrue(model.dirty)

        QMetaObject.invokeMethod(
            editor, "change", Qt.ConnectionType.DirectConnection, Q_ARG("QVariant", "Atlas")
        )
        self.app.processEvents()
        self.assertFalse(model.dirty)


if __name__ == "__main__":
    unittest.main()
