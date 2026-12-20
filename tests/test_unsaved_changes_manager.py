import unittest

from PySide6.QtTest import QSignalSpy

from services.base_model import BaseModel
from services.unsaved_changes_manager import UnsavedChangesManager


class UnsavedChangesManagerTests(unittest.TestCase):
    def setUp(self) -> None:
        self.manager = UnsavedChangesManager()
        self.first = BaseModel(
            unsaved_changes_manager=self.manager,
            form_id="first",
            form_title="Premier formulaire",
            form_page="first/edit",
        )
        self.second = BaseModel(
            unsaved_changes_manager=self.manager,
            form_id="second",
            form_title="Deuxième formulaire",
            form_page="second/edit",
        )

    def test_actual_changes_and_reverts_update_dirty_state(self) -> None:
        self.first.captureBaseline({"name": "Atlas"})
        self.first.updateDraft({"name": "Atlas"})
        self.assertFalse(self.first.dirty)

        self.first.updateDraft({"name": "Azenz"})
        self.assertTrue(self.first.dirty)

        self.first.updateDraft({"name": "Atlas"})
        self.assertFalse(self.first.dirty)

    def test_scoped_action_only_reports_affected_form(self) -> None:
        self.first.captureBaseline({"value": 1})
        self.second.captureBaseline({"value": 1})
        self.first.updateDraft({"value": 2})
        self.second.updateDraft({"value": 2})

        self.manager.requestAction("back", ["first"])

        self.assertEqual([form["id"] for form in self.manager.affectedForms], ["first"])

    def test_save_sequence_only_approves_after_every_form_is_clean(self) -> None:
        for model in (self.first, self.second):
            model.captureBaseline({"value": 1})
            model.updateDraft({"value": 2})
        saves = QSignalSpy(self.manager.saveRequested)
        approved = QSignalSpy(self.manager.actionApproved)

        self.manager.requestAction("exit", [])
        self.manager.saveAndContinue()
        self.assertEqual(saves.at(0)[0], "first")

        self.first.acceptCurrentDraft()
        self.assertEqual(saves.at(1)[0], "second")
        self.assertEqual(approved.count(), 0)

        self.second.acceptCurrentDraft()
        self.assertEqual(approved.at(0)[0], "exit")

    def test_save_failure_blocks_pending_action(self) -> None:
        self.first.captureBaseline({"value": 1})
        self.first.updateDraft({"value": 2})
        failed = QSignalSpy(self.manager.saveSequenceFailed)
        approved = QSignalSpy(self.manager.actionApproved)

        self.manager.requestAction("logout", [])
        self.manager.saveAndContinue()
        self.first.reportSaveFailure()

        self.assertEqual(failed.at(0)[0], "first")
        self.assertEqual(approved.count(), 0)
