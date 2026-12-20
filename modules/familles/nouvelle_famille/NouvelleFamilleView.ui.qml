import QtQuick
import QtQuick.Controls.Basic as C
import QtQuick.Layouts
import "../../../qml/controls"
import "../../../qml/theme"

Rectangle {
    id: root
    color: Colors.canvas
    property string formError: ""
    property bool busy: false
    property bool canSave: false
    property alias codeField: code
    property alias nameField: name
    property alias descriptionField: description
    property alias typeField: familyType
    property alias vatField: vat
    property alias stockCheck: stockCheck
    property alias backButton: back
    property alias saveButton: save

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: Math.max(width, 760)
            contentHeight: card.height + 32
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Rectangle {
                id: card
                x: 16
                y: 16
                width: Math.min(scroller.contentWidth - 32, 830)
                height: fields.implicitHeight + 40
                color: Colors.surface
                radius: 6
                border.color: Colors.border
                ColumnLayout {
                    id: fields
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 20
                    spacing: 16
                    Label {
                        text: qsTr("Informations générales")
                        color: Colors.navy
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        InputField {
                            id: code
                            label: qsTr("Code famille")
                            required: true
                            placeholderText: qsTr("Généré automatiquement")
                            Layout.preferredWidth: 240
                            trailingIcon: "refresh"
                            trailingToolTip: qsTr("Régénérer le code")
                        }
                        InputField {
                            id: name
                            label: qsTr("Nom de famille")
                            required: true
                            placeholderText: qsTr("Saisir le nom de la famille…")
                            Layout.fillWidth: true
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4
                        Label { text: qsTr("Description"); font.pixelSize: 12 }
                        C.TextArea {
                            id: description
                            Layout.fillWidth: true
                            Layout.preferredHeight: 74
                            placeholderText: qsTr("Description détaillée de la famille d'articles…")
                            wrapMode: TextEdit.Wrap
                            font.pixelSize: 12
                            color: Colors.text
                            background: Rectangle { color: Colors.surface; border.color: Colors.borderStrong; radius: 4 }
                        }
                    }
                    Item { Layout.preferredHeight: 2 }
                    Label {
                        text: qsTr("Paramètres de la famille")
                        color: Colors.navy
                        font.pixelSize: 13
                        font.bold: true
                    }
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 14
                        ColumnLayout {
                            Layout.preferredWidth: 240
                            spacing: 4
                            Label { text: qsTr("Type"); font.pixelSize: 12 }
                            AzenzComboBox {
                                id: familyType
                                model: [
                                    {text: qsTr("Marchandise"), value: "Marchandise"},
                                    {text: qsTr("Service"), value: "Service"},
                                    {text: qsTr("Numérique"), value: "Numérique"},
                                    {text: qsTr("Matière première"), value: "Matière première"}
                                ]
                                currentIndex: 0
                                Layout.fillWidth: true
                            }
                        }
                        ColumnLayout {
                            Layout.preferredWidth: 160
                            spacing: 4
                            Label { text: qsTr("TVA"); font.pixelSize: 12 }
                            AzenzComboBox {
                                id: vat
                                model: [
                                    {text: "0 %", value: 0},
                                    {text: "7 %", value: 7},
                                    {text: "10 %", value: 10},
                                    {text: "14 %", value: 14},
                                    {text: "20 %", value: 20}
                                ]
                                currentIndex: 4
                                Layout.fillWidth: true
                            }
                        }
                        AzenzCheckBox {
                            id: stockCheck
                            text: qsTr("Suivi du stock")
                            checked: true
                            Layout.alignment: Qt.AlignBottom
                        }
                        Item { Layout.fillWidth: true }
                    }
                }
            }
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 58
            color: Colors.surface
            border.color: Colors.border
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 16
                anchors.rightMargin: 16
                spacing: 8
                Label {
                    text: root.formError
                    color: Colors.danger
                    visible: text !== ""
                    Layout.fillWidth: true
                }
                Item { Layout.fillWidth: true; visible: root.formError === "" }
                AzenzButton {
                    id: back
                    text: qsTr("Retour")
                    variant: "secondary"
                    size: "compact"
                }
                AzenzButton {
                    id: save
                    text: qsTr("Enregistrer")
                    iconName: "save"
                    size: "compact"
                    enabled: !root.busy && root.canSave
                }
            }
        }
    }
}
