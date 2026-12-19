import QtQuick
import QtQuick.Layouts
import "../../../qml/controls"
import "../../../qml/components"
import "../../../qml/theme"

Rectangle {
    id: root
    color: Colors.canvas
    property var rows: []
    property var columns: []
    property var documentTypes: []
    property string filterError: ""
    property bool busy: false
    property int totalCount: rows.length
    property bool loadingMore: false
    property bool serverSideSorting: false
    property alias grid: grid
    property alias codeFilter: filterBar.codeFilter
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
            border.color: Colors.border
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 6
                AzenzButton { id: create; text: qsTr("Nouveau"); iconName: "add"; size: "compact"; enabled: !root.busy }
                AzenzButton {
                    id: edit
                    text: qsTr("Modifier")
                    iconName: "edit"
                    variant: "secondary"
                    size: "compact"
                    enabled: !root.busy && grid.selectionCount === 1
                }
                AzenzButton {
                    id: remove
                    text: qsTr("Supprimer")
                    iconName: "delete"
                    variant: "danger"
                    size: "compact"
                    enabled: !root.busy && grid.selectionCount > 0
                }
                AzenzButton {
                    id: duplicate
                    text: qsTr("Dupliquer")
                    iconName: "copy"
                    variant: "secondary"
                    size: "compact"
                    enabled: !root.busy && grid.selectionCount === 1
                }
                AzenzButton {
                    id: printAction
                    text: qsTr("Imprimer")
                    iconName: "print"
                    variant: "secondary"
                    size: "compact"
                    enabled: !root.busy
                }
                AzenzButton {
                    id: exportAction
                    text: qsTr("Exporter Excel")
                    iconName: "table"
                    variant: "secondary"
                    size: "compact"
                    enabled: !root.busy && root.rows.length > 0
                }
                Item { Layout.fillWidth: true }
                AzenzButton {
                    id: refresh
                    text: qsTr("Actualiser")
                    iconName: "refresh"
                    variant: "secondary"
                    size: "compact"
                    enabled: !root.busy
                }
            }
        }

        DocumentFilterBar {
            id: filterBar
            Layout.fillWidth: true
            documentTypes: root.documentTypes
            codeObjectName: "stockCodeFilter"
            applyObjectName: "stockApplyFilter"
            resetObjectName: "stockResetFilter"
        }
        Label {
            text: root.filterError
            visible: text !== ""
            color: Colors.danger
            Layout.fillWidth: true
            Layout.leftMargin: 12
        }

        DataGrid {
            id: grid
            objectName: "stockGrid"
            rows: root.rows
            columns: root.columns
            totalCount: root.totalCount
            loadingMore: root.loadingMore
            serverSideSorting: root.serverSideSorting
            density: "compact"
            footerSummary: qsTr("Lignes : %1 • Sélectionnés : %2").arg(root.rows.length).arg(selectionCount)
            footerHint: qsTr("Défilement continu")
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 180
            Layout.margins: 12
        }

    }
}
