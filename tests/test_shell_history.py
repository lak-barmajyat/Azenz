import os
import unittest
from pathlib import Path

os.environ.setdefault("QT_QPA_PLATFORM", "offscreen")
os.environ.setdefault("QT_QUICK_BACKEND", "software")

from PySide6.QtCore import Q_ARG, QMetaObject, QObject, Qt, QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine
from PySide6.QtTest import QSignalSpy

from services.base_model import BaseModel
from services.unsaved_changes_manager import UnsavedChangesManager

ROOT = Path(__file__).resolve().parents[1]


class ShellHistoryTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls) -> None:
        cls.app = QGuiApplication.instance() or QGuiApplication([])

    def setUp(self) -> None:
        self.engine = QQmlEngine()
        self.engine.addImportPath(str(ROOT / "qml"))
        self.manager = UnsavedChangesManager()
        self.sales_form = BaseModel(
            unsaved_changes_manager=self.manager,
            form_id="sales-document",
            form_title="Document de vente",
            form_page="sales/new",
        )
        self.client_form = BaseModel(
            unsaved_changes_manager=self.manager,
            form_id="client",
            form_title="Client",
            form_page="clients/new",
        )
        self.engine.rootContext().setContextProperty("unsavedChangesManager", self.manager)
        self.component = QQmlComponent(
            self.engine, QUrl.fromLocalFile(str(ROOT / "modules/shell/Shell.qml"))
        )
        self.shell = self.component.create()
        self.assertIsNotNone(self.shell, [error.toString() for error in self.component.errors()])

    def tearDown(self) -> None:
        self.engine.deleteLater()
        self.app.processEvents()

    def invoke(self, method: str, *arguments: object) -> None:
        invoked = QMetaObject.invokeMethod(
            self.shell,
            method,
            Qt.ConnectionType.DirectConnection,
            *(Q_ARG("QVariant", argument) for argument in arguments),
        )
        self.assertTrue(invoked)

    def test_back_navigation_collapses_two_page_cycle(self) -> None:
        self.invoke("showPage", "sales", True)
        self.invoke("showPage", "payments", True)
        self.invoke("showPage", "sales", True)

        self.invoke("goBack", "dashboard")
        self.assertEqual(self.shell.property("currentPage"), "payments")
        self.assertEqual(self.shell.property("pageHistory").toVariant(), ["dashboard"])

        self.invoke("goBack", "dashboard")
        self.assertEqual(self.shell.property("currentPage"), "dashboard")
        self.assertEqual(self.shell.property("pageHistory").toVariant(), [])

    def test_back_navigation_walks_backward_without_recording(self) -> None:
        self.invoke("showPage", "sales", True)
        self.invoke("showPage", "sales/new", True)
        self.invoke("showPage", "payments/edit", True)

        self.invoke("goBack", "payments")
        self.assertEqual(self.shell.property("currentPage"), "sales/new")

        self.invoke("goBack", "sales")
        self.assertEqual(self.shell.property("currentPage"), "sales")

        self.invoke("goBack", "dashboard")
        self.assertEqual(self.shell.property("currentPage"), "dashboard")

    def test_active_module_single_click_preserves_restored_page(self) -> None:
        self.invoke("showPage", "sales", True)
        self.invoke("showPage", "sales/new", True)
        self.invoke("navigateModule", "purchases")

        self.invoke("navigateModule", "sales")
        self.assertEqual(self.shell.property("currentPage"), "sales/new")

    def test_module_navigation_keeps_unsaved_form_open_without_prompting(self) -> None:
        self.sales_form.captureBaseline({"code": "FA-001"})
        self.sales_form.updateDraft({"code": "FA-002"})
        dialog_spy = QSignalSpy(self.manager.dialogRequested)
        self.invoke("showPage", "sales/new", True)

        self.invoke("navigateModule", "purchases")
        self.app.processEvents()

        self.assertEqual(self.shell.property("currentPage"), "purchases")
        self.assertTrue(self.sales_form.dirty)
        self.assertEqual(dialog_spy.count(), 0)

        self.invoke("navigateModule", "sales")
        self.assertEqual(self.shell.property("currentPage"), "sales/new")

        self.invoke("navigateModule", "sales")
        self.assertEqual(self.shell.property("currentPage"), "sales/new")

    def test_active_module_reinitialize_resets_restored_page_to_list(self) -> None:
        self.invoke("showPage", "sales", True)
        self.invoke("showPage", "sales/new", True)

        self.invoke("reinitializeModule", "sales")
        self.assertEqual(self.shell.property("currentPage"), "sales")
        self.assertEqual(self.shell.property("lastModulePages").toVariant()["sales"], "sales")
        self.assertNotIn("sales/new", self.shell.property("pageHistory").toVariant())

    def test_active_list_reinitialize_uses_the_list_refresh_action(self) -> None:
        self.shell.setProperty("previewMode", True)
        self.invoke("showPage", "sales", True)
        self.app.processEvents()
        refresh_spy = QSignalSpy(self.shell.salesActionRequested)

        self.invoke("reinitializeModule", "sales")
        self.app.processEvents()

        self.assertEqual(self.shell.property("currentPage"), "sales")
        self.assertEqual(refresh_spy.count(), 1)
        self.assertEqual(refresh_spy.at(0)[0], "refresh")
        self.assertEqual(refresh_spy.at(0)[1].toVariant(), [])

    def test_inactive_module_reinitialize_does_not_switch_or_reset(self) -> None:
        self.invoke("showPage", "sales", True)
        self.invoke("showPage", "sales/new", True)

        self.invoke("reinitializeModule", "purchases")

        self.assertEqual(self.shell.property("currentPage"), "sales/new")

    def test_payments_module_loads_on_navigation(self) -> None:
        self.invoke("navigateModule", "payments")
        self.app.processEvents()

        self.assertEqual(self.shell.property("currentPage"), "payments")
        self.assertIsNotNone(self.shell.property("payments"))

    def test_logout_requires_confirmation(self) -> None:
        dialog = self.shell.findChild(QObject, "logoutConfirmationDialog")
        self.assertIsNotNone(dialog)
        logout_spy = QSignalSpy(self.shell.logoutRequested)

        self.invoke("handleMenuCommand", "logout")
        self.app.processEvents()

        self.assertEqual(logout_spy.count(), 0)
        self.assertEqual(dialog.property("message"), "Voulez-vous vraiment vous déconnecter ?")

    def test_back_guard_only_includes_affected_form(self) -> None:
        self.sales_form.captureBaseline({"code": "FA-001"})
        self.client_form.captureBaseline({"name": "Atlas"})
        self.sales_form.updateDraft({"code": "FA-002"})
        self.client_form.updateDraft({"name": "Azenz"})

        self.invoke("requestGuardedAction", "back:sales", ["sales-document"])
        self.app.processEvents()

        self.assertEqual(
            [form["id"] for form in self.manager.affectedForms],
            ["sales-document"],
        )

    def test_logout_guard_includes_every_dirty_form(self) -> None:
        self.sales_form.captureBaseline({"code": "FA-001"})
        self.client_form.captureBaseline({"name": "Atlas"})
        self.sales_form.updateDraft({"code": "FA-002"})
        self.client_form.updateDraft({"name": "Azenz"})
        logout_spy = QSignalSpy(self.shell.logoutRequested)

        self.invoke("handleMenuCommand", "logout")
        self.app.processEvents()

        self.assertEqual(logout_spy.count(), 0)
        self.assertEqual(
            {form["id"] for form in self.manager.affectedForms},
            {"sales-document", "client"},
        )

    def test_logout_reset_destroys_views_and_clears_navigation_state(self) -> None:
        self.invoke("showPage", "sales", True)
        self.invoke("openSalesDocument", "edit", 42, "payments/edit")
        self.invoke("showPage", "payments", True)
        self.app.processEvents()
        self.assertIsNotNone(self.shell.property("sales"))
        self.assertIsNotNone(self.shell.property("document"))
        self.assertIsNotNone(self.shell.property("payments"))

        self.invoke("resetAfterLogout")
        self.app.processEvents()

        self.assertEqual(self.shell.property("currentPage"), "dashboard")
        self.assertEqual(self.shell.property("pageHistory").toVariant(), [])
        self.assertEqual(self.shell.property("visitedPages").toVariant(), {})
        self.assertEqual(
            self.shell.property("lastModulePages").toVariant(),
            {
                "sales": "sales",
                "purchases": "purchases",
                "payments": "payments",
                "stock": "stock",
                "articles": "articles",
                "clients": "clients",
                "suppliers": "suppliers",
                "families": "families",
            },
        )
        self.assertEqual(self.shell.property("documentAction"), "new")
        self.assertEqual(self.shell.property("documentId"), 0)
        self.assertEqual(self.shell.property("salesDocumentReturnPage"), "sales")
        self.assertIsNone(self.shell.property("sales"))
        self.assertIsNone(self.shell.property("document"))
        self.assertIsNone(self.shell.property("payments"))

    def test_file_menu_creation_commands_open_editors(self) -> None:
        commands = [
            ("new-sales", "sales/new"),
            ("new-purchases", "purchases/new"),
            ("new-stock", "stock/new"),
            ("new-payment-client", "payments/edit"),
            ("new-article", "articles/new"),
            ("new-client", "clients/new"),
        ]

        for command, page in commands:
            with self.subTest(command=command):
                self.invoke("handleMenuCommand", command)
                self.app.processEvents()
                self.assertEqual(self.shell.property("currentPage"), page)


if __name__ == "__main__":
    unittest.main()
