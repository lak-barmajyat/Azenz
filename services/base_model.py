from __future__ import annotations

from copy import deepcopy
from typing import Any

from PySide6.QtCore import Property, QObject, Signal, Slot


class BaseModel(QObject):
    """Shared model state for independently tracked editable forms."""

    dirtyChanged = Signal()

    def __init__(
        self,
        parent: QObject | None = None,
        *,
        unsaved_changes_manager: Any = None,
        form_id: str = "",
        form_title: str = "",
        form_page: str = "",
    ) -> None:
        super().__init__(parent)
        self._form_id = form_id
        self._form_title = form_title
        self._form_page = form_page
        self._baseline: Any = {}
        self._draft: Any = {}
        self._dirty = False
        self._unsaved_changes_manager = unsaved_changes_manager
        if unsaved_changes_manager is not None and form_id:
            unsaved_changes_manager.register(self)

    @Property(str, constant=True)
    def formId(self) -> str:
        return self._form_id

    @property
    def form_id(self) -> str:
        return self._form_id

    @Property(str, constant=True)
    def formTitle(self) -> str:
        return self._form_title

    @property
    def form_title(self) -> str:
        return self._form_title

    @Property(str, constant=True)
    def formPage(self) -> str:
        return self._form_page

    @property
    def form_page(self) -> str:
        return self._form_page

    @Property(bool, notify=dirtyChanged)
    def dirty(self) -> bool:
        return self._dirty

    @Property(bool, notify=dirtyChanged)
    def hasChanges(self) -> bool:
        return self._dirty

    @Slot("QVariantMap")
    def captureBaseline(self, draft: dict[str, Any]) -> None:
        self._baseline = deepcopy(draft)
        self._draft = deepcopy(draft)
        self._set_dirty(False)

    @Slot("QVariantMap")
    def updateDraft(self, draft: dict[str, Any]) -> None:
        self._draft = deepcopy(draft)
        self._set_dirty(self._draft != self._baseline)

    @Slot(str, "QVariant")
    def updateBaselineField(self, key: str, value: Any) -> None:
        if not isinstance(self._baseline, dict) or not isinstance(self._draft, dict):
            return
        self._baseline[key] = deepcopy(value)
        self._draft[key] = deepcopy(value)
        self._set_dirty(self._draft != self._baseline)

    @Slot()
    def acceptCurrentDraft(self) -> None:
        self._baseline = deepcopy(self._draft)
        self._set_dirty(False)

    @Slot()
    def discardChanges(self) -> None:
        self._draft = deepcopy(self._baseline)
        self._set_dirty(False)

    @Slot()
    def reportSaveFailure(self) -> None:
        if self._unsaved_changes_manager is not None:
            self._unsaved_changes_manager.form_save_failed(self._form_id)

    def _set_dirty(self, dirty: bool) -> None:
        if self._dirty == dirty:
            return
        self._dirty = dirty
        self.dirtyChanged.emit()
