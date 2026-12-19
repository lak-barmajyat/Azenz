import QtQuick
import "../../../qml/components"

EntityListView {
    codePlaceholder: qsTr("Code famille")
    namePlaceholder: qsTr("Rechercher une famille…")
    emptyTitle: qsTr("Aucune famille trouvée")
    showTypeFilter: true
    typeOptions: [
        {text: qsTr("Tous les types"), value: ""},
        {text: qsTr("Marchandise"), value: "Marchandise"},
        {text: qsTr("Service"), value: "Service"},
        {text: qsTr("Numérique"), value: "Numérique"},
        {text: qsTr("Matière première"), value: "Matière première"}
    ]
    columns: [
        {key: "code", title: qsTr("CODE FAMILLE"), type: "code"},
        {key: "name", title: qsTr("NOM"), width: 240},
        {key: "description", title: qsTr("DESCRIPTION"), width: 360, fill: true, wrap: true},
        {key: "type", title: qsTr("TYPE")},
        {key: "vat", title: qsTr("TVA"), alignment: "right", suffix: "%"}
    ]
}
