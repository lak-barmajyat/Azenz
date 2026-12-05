from __future__ import annotations

import sys
from pathlib import Path

if not __package__:
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlApplicationEngine

from database.engine import database
from database.session import setup_session
from modules.reglements.liste_reglements import ListeReglementsModel
from modules.reglements.nouveau_reglement import NouveauReglementModel
from services.config import load_config
from services.logger import setup_logging
from services.paths import PROJECT_ROOT, QML_DIR

WINDOW_QML = """
import QtQuick
import QtQuick.Controls.Basic

ApplicationWindow {
    id: window
    property bool editing: false
    property string editorAction: "new"
    property int paymentId: 0
    property string paymentCategory: "clients"
    width: 1200
    height: 800
    minimumWidth: 900
    minimumHeight: 600
    visible: true
    title: qsTr("Azenz — Règlements")

    Loader {
        anchors.fill: parent
        sourceComponent: window.editing ? editorFrame : listFrame
    }
    Component {
        id: listFrame
        ListeReglements {
            onBackRequested: Qt.quit()
            onActionRequested: function(action, records) {
                var opensEditor = ["edit", "duplicate"].indexOf(action) >= 0
                                  && records.length === 1;
                if (action === "new" || opensEditor) {
                    window.editorAction = action;
                    window.paymentId = action === "new" ? 0 : records[0].id;
                    window.paymentCategory = action === "new" ? category : records[0].category;
                    window.editing = true;
                }
            }
        }
    }
    Component {
        id: editorFrame
        NouveauReglement {
            Component.onCompleted: openPayment(window.editorAction, window.paymentId,
                                               window.paymentCategory)
            onBackRequested: window.editing = false
        }
    }
}
"""


def main() -> int:
    setup_logging()
    database.setup(load_config().database)
    setup_session()
    app = QGuiApplication(sys.argv)
    engine = QQmlApplicationEngine()
    engine.addImportPath(str(PROJECT_ROOT))
    engine.addImportPath(str(QML_DIR))
    model = ListeReglementsModel(engine)
    editor_model = NouveauReglementModel(engine)
    engine.rootContext().setContextProperty("listeReglementsModel", model)
    engine.rootContext().setContextProperty("nouveauReglementModel", editor_model)
    app.aboutToQuit.connect(model.shutdown)
    app.aboutToQuit.connect(editor_model.shutdown)
    try:
        engine.loadData(
            WINDOW_QML.encode("utf-8"),
            QUrl.fromLocalFile(str(PROJECT_ROOT / "modules/reglements/main.qml")),
        )
        if not engine.rootObjects():
            return 1
        return app.exec()
    finally:
        model.shutdown()
        editor_model.shutdown()
        database.close()


if __name__ == "__main__":
    sys.exit(main())
