import os
import unittest

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlEngine

from services import application
from services.unsaved_changes_manager import UnsavedChangesManager
from services.user_session import UserSession


class SessionLifecycleTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def test_logout_destroys_models_and_next_login_creates_fresh_ones(self) -> None:
        lifecycle_type = getattr(application, "SessionLifecycle", None)
        self.assertIsNotNone(lifecycle_type, "SessionLifecycle must own per-login models")
        engine = QQmlEngine()
        manager = UnsavedChangesManager()
        lifecycle = lifecycle_type(engine, UserSession(), manager)
        self.addCleanup(lifecycle.shutdown)
        self.addCleanup(engine.deleteLater)

        lifecycle.startSession()
        first_document = engine.rootContext().contextProperty("nouveauDocModel")
        first_sales_list = engine.rootContext().contextProperty("listeVentesModel")
        self.assertIsNotNone(first_document)
        self.assertIsNotNone(first_sales_list)
        first_document.captureBaseline({"code": "FA001"})
        first_document.updateDraft({"code": "FA002"})
        self.assertTrue(manager.hasUnsavedChanges)

        lifecycle.endSession()
        self.app.processEvents()

        self.assertIsNone(engine.rootContext().contextProperty("nouveauDocModel"))
        self.assertIsNone(engine.rootContext().contextProperty("listeVentesModel"))
        self.assertFalse(manager.hasUnsavedChanges)

        lifecycle.startSession()
        second_document = engine.rootContext().contextProperty("nouveauDocModel")
        second_sales_list = engine.rootContext().contextProperty("listeVentesModel")
        self.assertIsNot(second_document, first_document)
        self.assertIsNot(second_sales_list, first_sales_list)


if __name__ == "__main__":
    unittest.main()
