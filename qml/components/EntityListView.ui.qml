import QtQuick
import QtQuick.Layouts
import "../controls"
import "../theme"

Rectangle {
    id: root
    color: Colors.canvas
    property var records: []
    property var columns: []
    property var typeOptions: []
    property int totalCount: records.length
    property bool loadingMore: false
    property bool serverSideSorting: false
    property string codePlaceholder: ""
    property string namePlaceholder: ""
    property string emptyTitle: qsTr("Aucun résultat")
    property bool showTypeFilter: false
    property alias grid: grid
    property alias codeFilter: codeFilter
    property alias nameFilter: nameFilter
    property alias typeFilter: typeFilter
    property alias actions: actions
    property alias newButton: create
    property alias editButton: edit
    property alias deleteButton: remove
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
                Item { Layout.fillWidth: true }
                AzenzButton {
                    id: refresh
                    text: qsTr("Actualiser")
                    iconName: "refresh"
                    variant: "secondary"
                    size: "compact"
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            implicitHeight: filters.implicitHeight + 20
            color: Colors.canvas
            border.color: Colors.border
            Flow {
                id: filters
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 10
                spacing: 8
                AzenzTextField {
                    id: codeFilter
                    width: 150
                    height: 30
                    placeholderText: root.codePlaceholder
                }
                AzenzTextField {
                    id: nameFilter
                    width: 250
                    height: 30
                    placeholderText: root.namePlaceholder
                }
                AzenzComboBox {
                    id: typeFilter
                    visible: root.showTypeFilter
                    width: 160
                    height: 30
                    model: root.typeOptions
                    currentIndex: 0
                }
                Item {
                    width: filters.width >= (root.showTypeFilter ? 600 : 432) + actions.implicitWidth
                           ? filters.width - (root.showTypeFilter ? 600 : 432) : filters.width
                    height: 30
                    FilterActions {
                        id: actions
                        anchors.right: parent.right
                        width: Math.min(implicitWidth, parent.width)
                        height: parent.height
                    }
                }
            }
        }

        DataGrid {
            id: grid
            rows: root.records
            columns: root.columns
            density: "compact"
            headerBackground: Colors.navy
            headerForeground: Colors.surface
            viewState: root.records.length === 0 ? "empty" : "default"
            totalCount: root.totalCount
            loadingMore: root.loadingMore
            serverSideSorting: root.serverSideSorting
            emptyTitle: root.emptyTitle
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 12
        }
    }
}
