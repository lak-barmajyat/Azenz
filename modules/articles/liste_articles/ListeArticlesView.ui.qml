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
    property var familyCodes: []
    property var families: []
    property alias grid: grid
    property alias codeFilter: codeFilter
    property alias designationFilter: designationFilter
    property alias familyCodeFilter: familyCodeFilter
    property alias familyFilter: familyFilter
    property alias applyButton: actions.applyButton
    property alias resetButton: actions.resetButton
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
                    width: 140
                    height: 30
                    placeholderText: qsTr("Code article")
                }
                AzenzTextField {
                    id: designationFilter
                    width: 245
                    height: 30
                    placeholderText: qsTr("Désignation")
                }
                AzenzComboBox {
                    id: familyCodeFilter
                    width: 160
                    height: 30
                    model: root.familyCodes
                    currentIndex: 0
                }
                AzenzComboBox {
                    id: familyFilter
                    width: 190
                    height: 30
                    model: root.families
                    currentIndex: 0
                }
                Item {
                    width: filters.width >= 735 + actions.implicitWidth + 4 * filters.spacing
                           ? filters.width - 735 - 4 * filters.spacing : filters.width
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
            objectName: "articlesGrid"
            rows: root.records
            columns: root.columns
            density: "compact"
            headerBackground: Colors.navy
            headerForeground: Colors.surface
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.margins: 12
        }
    }
}
