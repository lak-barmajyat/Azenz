import QtQuick
import "../../../qml/components"

EntityListView {
    codePlaceholder: qsTr("Code client")
    namePlaceholder: qsTr("Rechercher un client…")
    emptyTitle: qsTr("Aucun client trouvé")
    columns: [
        {key: "code", title: qsTr("CODE CLIENT"), type: "code", width: 150},
        {key: "name", title: qsTr("CLIENT"), width: 300},
        {key: "description", title: qsTr("DESCRIPTION"), width: 380, fill: true, wrap: true}
    ]
}
