import QtQuick
import QtQuick.Layouts
import "../../qml/components"
import "../../qml/controls"
import "../../qml/theme"

Rectangle {
    id: root
    property string errorMessage: ""
    property bool busy: false
    property bool financialLocked: false
    property bool paymentReadOnly: false
    property var tierOptions: []
    property var documentOptions: []
    property var availableDocumentRows: []
    property var allocationRows: []
    property string paymentTotalText: "0,00 MAD"
    property string allocatedTotalText: "0,00 MAD"
    property string unallocatedTotalText: "0,00 MAD"
    property string allocationWarning: ""
    property alias codeField: code
    property alias tierPicker: tier
    property alias dateField: paymentDate
    property alias modePicker: mode
    property alias statusPicker: status
    property alias amountField: amount
    property alias referenceField: reference
    property alias descriptionField: description
    property alias documentPicker: document
    property alias allocationAmountField: allocationAmount
    property alias addAllocationButton: addAllocation
    property alias removeAllocationButton: removeAllocation
    property alias allocationGrid: allocationGrid
    property alias availableDocumentGrid: availableDocumentGrid
    property alias backButton: back
    property alias saveButton: save

    color: Colors.canvas
    LayoutMirroring.enabled: Theme.rightToLeft
    LayoutMirroring.childrenInherit: true

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 12
        spacing: 9

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: fields.implicitHeight + 16
            color: Colors.surface
            border.color: Colors.border
            radius: 4
            GridLayout {
                id: fields
                anchors.fill: parent
                anchors.margins: 8
                columns: width < 1000 ? 3 : 4
                columnSpacing: 9
                rowSpacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Code règlement"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzTextField { id: code; Layout.fillWidth: true; inputType: "documentCode"; readOnly: root.financialLocked || root.paymentReadOnly }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Tiers"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzComboBox { id: tier; Layout.fillWidth: true; model: root.tierOptions; searchable: true; enabled: !root.busy && !root.financialLocked && !root.paymentReadOnly }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Date"); color: Colors.textSecondary; font.pixelSize: 10 }
                    DateInput { id: paymentDate; Layout.fillWidth: true; readOnly: root.financialLocked || root.paymentReadOnly }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Mode de règlement"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzComboBox {
                        id: mode
                        Layout.fillWidth: true
                        model: [qsTr("Virement Bancaire"), qsTr("Chèque"), qsTr("Traite"), qsTr("Espèces"), qsTr("Carte Bancaire")]
                        enabled: !root.busy && !root.financialLocked && !root.paymentReadOnly
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Montant"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzTextField { id: amount; Layout.fillWidth: true; inputType: "currency"; readOnly: root.financialLocked || root.paymentReadOnly }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Statut initial"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzComboBox { id: status; Layout.fillWidth: true; model: [qsTr("Brouillon"), qsTr("Validé"), qsTr("Impayé")]; enabled: !root.busy && !root.financialLocked && !root.paymentReadOnly }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Référence de pièce"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzTextField { id: reference; Layout.fillWidth: true; readOnly: root.paymentReadOnly }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Description"); color: Colors.textSecondary; font.pixelSize: 10 }
                    AzenzTextField { id: description; Layout.fillWidth: true; readOnly: root.paymentReadOnly }
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 54
            color: Colors.surface
            border.color: Colors.border
            radius: 4
            RowLayout {
                anchors.fill: parent
                anchors.margins: 8
                spacing: 8
                Label { text: qsTr("Affecter à"); color: Colors.textSecondary }
                AzenzComboBox { id: document; Layout.fillWidth: true; model: root.documentOptions; searchable: true; enabled: !root.busy && !root.paymentReadOnly }
                AzenzTextField { id: allocationAmount; Layout.preferredWidth: 170; inputType: "currency"; placeholderText: qsTr("Montant"); readOnly: root.paymentReadOnly }
                AzenzButton { id: addAllocation; text: qsTr("Ajouter"); iconName: "add"; size: "compact"; enabled: !root.busy && !root.paymentReadOnly && document.currentIndex >= 0 }
                AzenzButton { id: removeAllocation; text: qsTr("Retirer"); iconName: "delete"; variant: "secondary"; size: "compact"; enabled: !root.busy && !root.paymentReadOnly && allocationGrid.selectionCount > 0 }
            }
        }

        DataGrid {
            id: availableDocumentGrid
            Layout.fillWidth: true
            Layout.preferredHeight: 150
            Layout.minimumHeight: 110
            rows: root.availableDocumentRows
            selectable: false
            columns: [
                {key: "documentCode", title: qsTr("DOCUMENTS DISPONIBLES"), type: "code", width: 185},
                {key: "documentType", title: qsTr("TYPE"), width: 160},
                {key: "date", title: qsTr("DATE"), type: "date", alignment: "center", width: 105},
                {key: "total", title: qsTr("TOTAL TTC"), type: "currency", suffix: "MAD", alignment: "right", width: 125},
                {key: "paid", title: qsTr("DÉJÀ PAYÉ"), type: "currency", suffix: "MAD", alignment: "right", width: 125},
                {key: "remaining", title: qsTr("RESTE DOC"), type: "currency", suffix: "MAD", alignment: "right", width: Math.max(125, availableDocumentGrid.width - 700)}
            ]
            compactEmptyState: true
            emptyTitle: qsTr("Aucun document disponible")
            footerSummary: qsTr("%1 document(s) disponible(s) • Double-cliquez pour ouvrir").arg(root.availableDocumentRows.length)
            footerHint: ""
        }

        DataGrid {
            id: allocationGrid
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.minimumHeight: 180
            rows: root.allocationRows
            columns: [
                {key: "documentCode", title: qsTr("DOCUMENT"), type: "code", width: 135},
                {key: "documentType", title: qsTr("TYPE"), width: 140},
                {key: "date", title: qsTr("DATE"), type: "date", alignment: "center", width: 105},
                {key: "total", title: qsTr("TOTAL TTC"), type: "currency", suffix: "MAD", alignment: "right", width: 125},
                {key: "paid", title: qsTr("DÉJÀ PAYÉ"), type: "currency", suffix: "MAD", alignment: "right", width: 125},
                {key: "remaining", title: qsTr("RESTE DOC"), type: "currency", suffix: "MAD", alignment: "right", width: 125},
                {key: "amount", title: qsTr("AFFECTÉ"), type: "currency", suffix: "MAD", alignment: "right", width: Math.max(125, allocationGrid.width - 855)}
            ]
            footerSummary: qsTr("%1 affectation(s) • Double-cliquez pour ouvrir").arg(root.allocationRows.length)
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            FinancialTotal { title: qsTr("Montant règlement"); amountText: root.paymentTotalText; Layout.preferredWidth: 180 }
            FinancialTotal { title: qsTr("Montant affecté"); amountText: root.allocatedTotalText; Layout.preferredWidth: 180 }
            FinancialTotal { title: qsTr("Montant non affecté"); amountText: root.unallocatedTotalText; emphasized: true; Layout.preferredWidth: 190 }
            Item { Layout.fillWidth: true }
        }

        Label {
            text: root.allocationWarning
            visible: text !== ""
            color: Colors.warning
            font.weight: Font.DemiBold
            Layout.fillWidth: true
        }

        Label { text: root.errorMessage; visible: text !== ""; color: Colors.danger; Layout.fillWidth: true }

        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            AzenzButton { id: back; text: qsTr("Retour"); iconName: "left"; variant: "secondary"; enabled: !root.busy }
            AzenzButton { id: save; text: qsTr("Enregistrer"); iconName: "save"; enabled: !root.busy && !root.paymentReadOnly }
        }
    }
}
