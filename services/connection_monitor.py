"""Background database connectivity monitoring for the application shell."""

from __future__ import annotations

from collections.abc import Callable

from PySide6.QtCore import Property, QObject, QThread, QTimer, Signal, Slot
from sqlalchemy.exc import SQLAlchemyError

from database.engine import check_database_connection


class _ConnectionThread(QThread):
    checked = Signal(bool)

    def __init__(self, operation: Callable[[], None], parent: QObject) -> None:
        super().__init__(parent)
        self._operation = operation

    def run(self) -> None:
        try:
            self._operation()
        except (SQLAlchemyError, RuntimeError, OSError):
            self.checked.emit(False)
        else:
            self.checked.emit(True)


class DatabaseConnectionMonitor(QObject):
    """Periodically checks whether the configured application database is reachable."""

    connectedChanged = Signal()

    def __init__(self, parent: QObject | None = None, *, interval_ms: int = 5000) -> None:
        super().__init__(parent)
        self._connected = False
        self._worker: _ConnectionThread | None = None
        self._timer = QTimer(self)
        self._timer.setInterval(interval_ms)
        self._timer.timeout.connect(self.check)

    @Property(bool, notify=connectedChanged)
    def connected(self) -> bool:
        return self._connected

    @Slot()
    def start(self) -> None:
        self.check()
        self._timer.start()

    @Slot()
    def check(self) -> None:
        if self._worker is not None:
            return
        self._worker = _ConnectionThread(check_database_connection, self)
        self._worker.checked.connect(self._set_connected)
        self._worker.finished.connect(self._complete)
        self._worker.start()

    @Slot(bool)
    def _set_connected(self, connected: bool) -> None:
        if self._connected == connected:
            return
        self._connected = connected
        self.connectedChanged.emit()

    @Slot()
    def _complete(self) -> None:
        worker = self._worker
        if worker is None:
            return
        self._worker = None
        worker.deleteLater()

    @Slot()
    def shutdown(self) -> None:
        self._timer.stop()
        worker = self._worker
        if worker is not None:
            worker.wait()
            self._worker = None
            worker.deleteLater()
