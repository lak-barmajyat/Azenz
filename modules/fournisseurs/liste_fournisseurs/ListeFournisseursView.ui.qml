import QtQuick
import "../../../qml/components"

EntityListView {
    codePlaceholder: qsTr("Code fournisseur")
    namePlaceholder: qsTr("Rechercher un fournisseur…")
    emptyTitle: qsTr("Aucun fournisseur trouvé")
    columns: [
        {key: "code", title: qsTr("CODE FOURNISSEUR"), type: "code"},
        {key: "name", title: qsTr("FOURNISSEUR"), width: 300},
        {key: "description", title: qsTr("DESCRIPTION"), width: 380, fill: true, wrap: true}
    ]
}
