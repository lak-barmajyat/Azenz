from __future__ import annotations

from typing import Any

from PySide6.QtCore import Property, QObject, Signal, Slot

from services.base_model import BaseModel


class UnsavedChangesManager(QObject):
    """Coordinates guarded actions across all registered editable forms."""

    dirtyFormsChanged = Signal()
    affectedFormsChanged = Signal()
    dialogRequested = Signal()
    actionApproved = Signal(str)
    saveRequested = Signal(str)
    focusRequested = Signal(str)
    saveSequenceFailed = Signal(str)

    def __init__(self, parent: QObject | None = None) -> None:
        super().__init__(parent)
        self._forms: dict[str, BaseModel] = {}
        self._affected_ids: list[str] = []
        self._pending_action = ""
        self._save_queue: list[str] = []
        self._current_save = ""

    def register(self, model: BaseModel) -> None:
        form_id = model.form_id
        if not form_id or form_id in self._forms:
            return
        self._forms[form_id] = model
        model.dirtyChanged.connect(self._on_dirty_changed)
        self.dirtyFormsChanged.emit()

    @Slot()
    def reset(self) -> None:
        """Forget every form and pending action at a session boundary."""
        for model in self._forms.values():
            try:
                model.dirtyChanged.disconnect(self._on_dirty_changed)
            except RuntimeError:
                pass
        self._forms.clear()
        self._affected_ids = []
        self._pending_action = ""
        self._save_queue = []
        self._current_save = ""
        self.dirtyFormsChanged.emit()
        self.affectedFormsChanged.emit()

    @Property(list, notify=dirtyFormsChanged)
    def dirtyForms(self) -> list[dict[str, Any]]:
        return [self._describe(model) for model in self._forms.values() if model.dirty]

    @Property(list, notify=affectedFormsChanged)
    def affectedForms(self) -> list[dict[str, Any]]:
        return [
            self._describe(self._forms[form_id])
            for form_id in self._affected_ids
            if form_id in self._forms and self._forms[form_id].dirty
        ]

    @Property(bool, notify=dirtyFormsChanged)
    def hasUnsavedChanges(self) -> bool:
        return any(model.dirty for model in self._forms.values())

    @Slot(str, "QVariantList")
    def requestAction(self, action: str, form_ids: list[str]) -> None:
        candidates = form_ids or list(self._forms)
        affected = [
            form_id
            for form_id in candidates
            if form_id in self._forms and self._forms[form_id].dirty
        ]
        if not affected:
            self.actionApproved.emit(action)
            return
        self._pending_action = action
        self._affected_ids = affected
        self._save_queue = []
        self._current_save = ""
        self.affectedFormsChanged.emit()
        self.dialogRequested.emit()

    @Slot()
    def saveAndContinue(self) -> None:
        self._save_queue = list(self._affected_ids)
        self._current_save = ""
        self._request_next_save()

    @Slot()
    def discardAndContinue(self) -> None:
        for form_id in self._affected_ids:
            model = self._forms.get(form_id)
            if model is not None:
                model.discardChanges()
        self._approve_pending_action()

    @Slot(str)
    def goToForm(self, form_id: str) -> None:
        if form_id not in self._affected_ids:
            return
        self.focusRequested.emit(form_id)
        self.cancel()

    @Slot()
    def cancel(self) -> None:
        self._pending_action = ""
        self._affected_ids = []
        self._save_queue = []
        self._current_save = ""
        self.affectedFormsChanged.emit()

    @Slot(str)
    def formSaveFailed(self, form_id: str) -> None:
        self.form_save_failed(form_id)

    def form_save_failed(self, form_id: str) -> None:
        if form_id != self._current_save:
            return
        self._save_queue = []
        self._current_save = ""
        self.saveSequenceFailed.emit(form_id)

    @Slot()
    def _on_dirty_changed(self) -> None:
        self.dirtyFormsChanged.emit()
        self.affectedFormsChanged.emit()
        if self._current_save:
            model = self._forms.get(self._current_save)
            if model is not None and not model.dirty:
                self._current_save = ""
                self._request_next_save()

    def _request_next_save(self) -> None:
        while self._save_queue:
            form_id = self._save_queue.pop(0)
            model = self._forms.get(form_id)
            if model is not None and model.dirty:
                self._current_save = form_id
                self.saveRequested.emit(form_id)
                return
        self._approve_pending_action()

    def _approve_pending_action(self) -> None:
        action = self._pending_action
        self.cancel()
        if action:
            self.actionApproved.emit(action)

    @staticmethod
    def _describe(model: BaseModel) -> dict[str, str]:
        return {"id": model.form_id, "title": model.form_title, "page": model.form_page}
