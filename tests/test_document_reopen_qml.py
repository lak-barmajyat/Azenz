import os
import unittest
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import QMetaObject, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

from modules.achats.nouveau_doc import NouveauDocModel as PurchaseModel
from modules.ventes.nouveau_doc import NouveauDocModel as SalesModel

ROOT = Path(__file__).resolve().parents[1]


class DocumentReopenQmlTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def test_edit_load_never_requests_or_applies_generated_codes(self):
        for area, model_type, context_name in (
            ("ventes", SalesModel, "nouveauDocModel"),
            ("achats", PurchaseModel, "nouveauDocAchatsModel"),
        ):
            with self.subTest(area=area):
                model = model_type(preview=True)
                engine = QQmlEngine()
                engine.rootContext().setContextProperty(context_name, model)
                component = QQmlComponent(engine)
                component.setData(
                    f"""
import QtQuick
import "../modules/{area}/nouveau_doc"
NouveauDoc {{
    opened: true
    function reopen() {{ openDocument("edit", 2); }}
}}
""".encode(),
                    QUrl.fromLocalFile(str(ROOT / "tests" / "ReopenHarness.qml")),
                )
                editor = component.create()
                self.assertIsNotNone(editor, [e.toString() for e in component.errors()])
                with patch.object(model, "_start_code") as generate:
                    for code in ("EXISTING-001", "EXISTING-002"):
                        QMetaObject.invokeMethod(editor, "reopen")
                        self.app.processEvents()
                        # Lookups finish before the existing document has loaded.
                        model.lookupsChanged.emit()
                        self.assertEqual(generate.call_count, 0)
                        editor.setProperty("documentCode", code)
                        # A late code response must never replace an edit's code.
                        model._document_code = "GENERATED-999"
                        model.documentCodeChanged.emit()
                        self.assertEqual(editor.property("documentCode"), code)
                editor.deleteLater()
                engine.deleteLater()
                model.shutdown()


if __name__ == "__main__":
    unittest.main()
