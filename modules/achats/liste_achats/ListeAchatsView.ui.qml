import QtQuick
import QtQuick.Layouts
import "../../../qml/controls"
import "../../../qml/components"
import "../../../qml/theme"

Rectangle {
    id: root
    color: Colors.canvas
    property var records: []
    property var columns: []
    property var documentTypes: []
    property string viewState: "default"
    property int totalCount: records.length
    property bool loadingMore: false
    property bool serverSideSorting: false
    property string filterError: ""
    property string userName: "Mohammed"
    property string connectionText: qsTr("Hors connexion")
    property bool connected: false
    property bool previewMode: false
    property alias grid: grid
    property alias codeFilter: filterBar.codeFilter
    property alias supplierCodeFilter: filterBar.partyCodeFilter
    property alias supplierFilter: filterBar.partyFilter
    property alias typeFilter: filterBar.typeFilter
    property alias fromDate: filterBar.fromDate
    property alias toDate: filterBar.toDate
    property alias applyButton: filterBar.applyButton
    property alias resetButton: filterBar.resetButton
    property alias newButton: create
    property alias editButton: edit
    property alias deleteButton: remove
    property alias duplicateButton: duplicate
    property alias printButton: printAction
    property alias exportButton: exportAction
    property alias refreshButton: refresh

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 50
            color: Colors.surface
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 6
                AzenzButton {
                    id: create
                    objectName: "achatsNewButton"
                    text: qsTr("Nouveau")
                    iconName: "add"
                    size: "compact"
                }
                AzenzButton {
                    id: edit
                    text: qsTr("Modifier")
                    iconName: "edit"
                    variant: "secondary"
                    size: "compact"
                    enabled: grid.selectionCount === 1
                }
                AzenzButton {
                    id: remove
                    text: qsTr("Supprimer")
                    iconName: "delete"
                    variant: "danger"
                    size: "compact"
                    enabled: grid.selectionCount > 0
                }
                AzenzButton {
                    id: duplicate
                    text: qsTr("Dupliquer")
                    iconName: "copy"
                    variant: "secondary"
                    size: "compact"
                    enabled: grid.selectionCount === 1
                }
                AzenzButton {
                    id: printAction
                    text: qsTr("Imprimer")
                    iconName: "print"
                    variant: "secondary"
                    size: "compact"
                    enabled: true
                }
                AzenzButton {
                    id: exportAction
                    text: qsTr("Exporter Excel")
                    iconName: "table"
                    variant: "secondary"
                    size: "compact"
                    enabled: root.records.length > 0
                }
                Item {
                    Layout.fillWidth: true
                }
                AzenzButton {
                    id: refresh
                    text: qsTr("Actualiser")
                    iconName: "refresh"
                    variant: "secondary"
                    size: "compact"
                }
            }
        }
        DocumentFilterBar {
            id: filterBar
            Layout.fillWidth: true
            documentTypes: root.documentTypes
            showPartyFilters: true
            partyCodePlaceholder: qsTr("Code fournisseur")
            partyPlaceholder: qsTr("Fournisseur")
            codeObjectName: "achatsCodeFilter"
            fromDateObjectName: "achatsFromDate"
            toDateObjectName: "achatsToDate"
            applyObjectName: "achatsApplyFilter"
            resetObjectName: "achatsResetFilter"
        }
        Label {
            text: root.filterError
            visible: text !== ""
            color: Colors.danger
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.topMargin: 6
        }
        DataGrid {
            id: grid
            objectName: "achatsGrid"
            rows: root.records
            columns: root.columns
            viewState: root.viewState
            totalCount: root.totalCount
            loadingMore: root.loadingMore
            serverSideSorting: root.serverSideSorting
            density: "compact"
            headerBackground: Colors.navy
            headerForeground: Colors.surface
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 12
        }
    }
}
