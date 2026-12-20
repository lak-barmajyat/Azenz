import QtQuick
import QtQuick.Controls.Basic as C
import QtQuick.Layouts
import "../controls"
import "../theme"

Rectangle {
    id: root
    color: Colors.canvas
    property string codeLabel: ""
    property string codePlaceholder: ""
    property string notePlaceholder: ""
    property string formError: ""
    property bool busy: false
    property bool canSave: false
    property alias codeField: code
    property alias companyField: company
    property alias tradeNameField: tradeName
    property alias phoneField: phone
    property alias secondaryPhoneField: secondaryPhone
    property alias emailField: email
    property alias addressField: address
    property alias postalCodeField: postalCode
    property alias cityField: city
    property alias taxIdField: taxId
    property alias iceField: ice
    property alias commentField: comment
    property alias backButton: back
    property alias saveButton: save

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: Math.max(width, 900)
            contentHeight: card.height + 32
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Rectangle {
                id: card
                x: 16
                y: 16
                width: scroller.contentWidth - 32
                height: form.implicitHeight + commentArea.implicitHeight + 60
                radius: 6
                color: Colors.surface
                border.color: Colors.border
                ColumnLayout {
                    id: form
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 20
                    spacing: 18
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 24
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 470
                            Layout.alignment: Qt.AlignTop
                            spacing: 12
                            Label {
                                text: qsTr("A. INFORMATIONS GÉNÉRALES")
                                color: Colors.navy
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                            InputField {
                                id: code
                                label: root.codeLabel
                                required: true
                                placeholderText: root.codePlaceholder
                                Layout.fillWidth: true
                                trailingIcon: "refresh"
                                trailingToolTip: qsTr("Régénérer le code")
                            }
                            InputField {
                                id: company
                                label: qsTr("Raison sociale")
                                required: true
                                placeholderText: qsTr("Saisir la raison sociale…")
                                Layout.fillWidth: true
                            }
                            InputField {
                                id: tradeName
                                label: qsTr("Nom commercial")
                                placeholderText: qsTr("Saisir le nom commercial…")
                                Layout.fillWidth: true
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 470
                            Layout.alignment: Qt.AlignTop
                            spacing: 12
                            Label {
                                text: qsTr("C. ADRESSE")
                                color: Colors.navy
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                            InputField {
                                id: address
                                label: qsTr("Adresse")
                                placeholderText: qsTr("N°, rue, quartier, zone industrielle…")
                                Layout.fillWidth: true
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                InputField {
                                    id: postalCode
                                    label: qsTr("Code postal")
                                    placeholderText: qsTr("Ex : 20000")
                                    Layout.fillWidth: true
                                }
                                InputField {
                                    id: city
                                    label: qsTr("Ville")
                                    placeholderText: qsTr("Ex : Casablanca")
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 24
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 470
                            Layout.alignment: Qt.AlignTop
                            spacing: 12
                            Label {
                                text: qsTr("B. COORDONNÉES")
                                color: Colors.navy
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                InputField {
                                    id: phone
                                    label: qsTr("Téléphone")
                                    placeholderText: qsTr("Ex : 0522-000000")
                                    Layout.fillWidth: true
                                }
                                InputField {
                                    id: secondaryPhone
                                    label: qsTr("Téléphone secondaire")
                                    placeholderText: qsTr("Ex : 0661-000000")
                                    Layout.fillWidth: true
                                }
                            }
                            InputField {
                                id: email
                                label: qsTr("Email")
                                placeholderText: qsTr("contact@entreprise.ma")
                                Layout.fillWidth: true
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.preferredWidth: 470
                            Layout.alignment: Qt.AlignTop
                            spacing: 12
                            Label {
                                text: qsTr("D. INFORMATIONS FISCALES")
                                color: Colors.navy
                                font.pixelSize: 12
                                font.bold: true
                            }
                            Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 12
                                InputField {
                                    id: taxId
                                    label: qsTr("Identifiant fiscal (IF)")
                                    placeholderText: qsTr("Ex : 12345678")
                                    Layout.fillWidth: true
                                }
                                InputField {
                                    id: ice
                                    label: qsTr("ICE")
                                    placeholderText: qsTr("Ex : 001234567890012")
                                    Layout.fillWidth: true
                                }
                            }
                        }
                    }
                }
                ColumnLayout {
                    id: commentArea
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: form.bottom
                    anchors.margins: 20
                    spacing: 6
                    Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                    Label { text: qsTr("Commentaire"); color: Colors.navy; font.pixelSize: 12 }
                    C.TextArea {
                        id: comment
                        Layout.fillWidth: true
                        Layout.preferredHeight: 80
                        placeholderText: root.notePlaceholder
                        wrapMode: TextEdit.Wrap
                        font.pixelSize: 12
                        color: Colors.text
                        background: Rectangle { color: Colors.surface; border.color: Colors.borderStrong; radius: 4 }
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
