import QtQuick
import QtQuick.Controls.Basic as C
import QtQuick.Layouts
import "../../../qml/components"
import "../../../qml/controls"
import "../../../qml/theme"

Rectangle {
    id: root
    property var rows: []
    property int clientCount: 0
    property int supplierCount: 0
    property string filterError: ""
    property bool busy: false
    property int totalCount: rows.length
    property bool loadingMore: false
    property bool serverSideSorting: false
    property alias activeTab: tabs.currentIndex
    property alias filters: filters
    property alias grid: grid
    property alias newClientButton: newClientButton
    property alias newSupplierButton: newSupplierButton
    property alias editButton: editButton
    property alias deleteButton: deleteButton
    property alias duplicateButton: duplicateButton
    property alias printButton: printButton
    property alias exportButton: exportButton
    property alias refreshButton: refreshButton

    color: Colors.canvas
    LayoutMirroring.enabled: Theme.rightToLeft
    LayoutMirroring.childrenInherit: true

    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.max(50, toolbarActions.implicitHeight + 16)
            color: Colors.surface
            border.color: Colors.border
            Flow {
                id: toolbarActions
                anchors.left: parent.left
                anchors.right: refreshButton.left
                anchors.top: parent.top
                anchors.leftMargin: 12
                anchors.rightMargin: 8
                anchors.topMargin: 11
                spacing: 6
                AzenzButton { id: newClientButton; text: qsTr("REG Client"); iconName: "add"; size: "compact"; enabled: !root.busy; tooltip: qsTr("Nouveau règlement client") }
                AzenzButton { id: newSupplierButton; text: qsTr("REG Fournisseur"); iconName: "add"; variant: "navy"; size: "compact"; enabled: !root.busy; tooltip: qsTr("Nouveau règlement fournisseur") }
                AzenzButton { id: editButton; text: qsTr("Modifier"); iconName: "edit"; variant: "secondary"; size: "compact"; enabled: !root.busy && grid.selectionCount === 1 }
                AzenzButton { id: deleteButton; text: qsTr("Annuler"); iconName: "delete"; variant: "danger"; size: "compact"; enabled: !root.busy && grid.selectionCount > 0 }
                AzenzButton { id: duplicateButton; text: qsTr("Dupliquer"); iconName: "copy"; variant: "secondary"; size: "compact"; enabled: !root.busy && grid.selectionCount === 1 }
                AzenzButton { id: printButton; text: qsTr("Imprimer"); iconName: "print"; variant: "secondary"; size: "compact"; enabled: !root.busy }
                AzenzButton { id: exportButton; text: qsTr("Exporter Excel"); iconName: "table"; variant: "secondary"; size: "compact"; enabled: !root.busy && root.rows.length > 0 }
            }
            AzenzButton {
                id: refreshButton
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.top: parent.top
                anchors.topMargin: 11
                text: qsTr("Actualiser")
                iconName: "refresh"
                variant: "secondary"
                size: "compact"
                enabled: !root.busy
            }
        }

        C.TabBar {
            id: tabs
            Layout.fillWidth: true
            Layout.preferredHeight: 37
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            Layout.topMargin: 8
            currentIndex: 0
            background: Rectangle {
                color: "transparent"
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Colors.border }
            }
            C.TabButton {
                id: clientsTab
                width: 132
                contentItem: RowLayout {
                    spacing: 7
                    Item { Layout.fillWidth: true }
                    Icon { name: "users"; color: clientsTab.checked ? Colors.accent : Colors.textSecondary; Layout.preferredWidth: 17; Layout.preferredHeight: 17 }
                    Label { text: qsTr("Clients"); color: clientsTab.checked ? Colors.navy : Colors.textSecondary; font.weight: clientsTab.checked ? Font.DemiBold : Font.Normal; font.pixelSize: 13 }
                    Badge { text: root.clientCount; variant: "neutral"; Layout.preferredHeight: 17 }
                    Item { Layout.fillWidth: true }
                }
                background: Rectangle {
                    color: clientsTab.checked ? Colors.surface : "transparent"
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Colors.accent; visible: clientsTab.checked }
                }
            }
            C.TabButton {
                id: suppliersTab
                width: 168
                contentItem: RowLayout {
                    spacing: 7
                    Item { Layout.fillWidth: true }
                    Icon { name: "truck"; color: suppliersTab.checked ? Colors.accent : Colors.textSecondary; Layout.preferredWidth: 17; Layout.preferredHeight: 17 }
                    Label { text: qsTr("Fournisseurs"); color: suppliersTab.checked ? Colors.navy : Colors.textSecondary; font.weight: suppliersTab.checked ? Font.DemiBold : Font.Normal; font.pixelSize: 13 }
                    Badge { text: root.supplierCount; variant: "neutral"; Layout.preferredHeight: 17 }
                    Item { Layout.fillWidth: true }
                }
                background: Rectangle {
                    color: suppliersTab.checked ? Colors.surface : "transparent"
                    Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: Colors.accent; visible: suppliersTab.checked }
                }
            }
        }

        ReglementsFilters {
            id: filters
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            Layout.topMargin: 8
            Layout.bottomMargin: 8
            suppliers: tabs.currentIndex === 1
        }

        Label {
            text: root.filterError
            visible: text !== ""
            color: Colors.danger
            Layout.fillWidth: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
        }

        DataGrid {
            id: grid
            objectName: "reglementsGrid"
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.leftMargin: 12
            Layout.rightMargin: 12
            Layout.bottomMargin: 12
            Layout.minimumHeight: root.height < 600 ? 140 : 156
            rows: root.rows
            totalCount: root.totalCount
            loadingMore: root.loadingMore
            serverSideSorting: root.serverSideSorting
            density: "compact"
            headerBackground: Colors.navy
            headerForeground: Colors.surface
            columns: [
                {key: "code", title: qsTr("Code règlement"), type: "code"},
                {key: "tier", title: tabs.currentIndex === 1 ? qsTr("Fournisseur") : qsTr("Client"), width: 240},
                {key: "mode", title: qsTr("Mode de règlement")},
                {key: "status", title: qsTr("Statut"), type: "status", sortable: false},
                {key: "date", title: qsTr("Date"), type: "date", alignment: "center"},
                {key: "amount", title: qsTr("Montant (MAD)"), type: "currency", suffix: qsTr("MAD"), alignment: "right"},
                {key: "documents", title: qsTr("Documents affectés"), width: 190},
                {key: "comment", title: qsTr("Commentaire"), width: 200, fill: true, wrap: true}
            ]
        }

    }
}
