import QtQuick
import QtQuick.Layouts
import "../../../qml/controls"
import "../../../qml/theme"

Rectangle {
    id: root
    color: Colors.canvas
    property var familyOptions: []
    property var typeOptions: []
    property var vatOptions: []
    property string imageSource: ""
    property real imageZoom: 1.0
    property real imageOffsetX: 0
    property real imageOffsetY: 0
    property string formError: ""
    property bool busy: false
    property bool canSave: false
    property alias codeField: code
    property alias designationField: designation
    property alias familyField: family
    property alias typeField: articleType
    property alias stockCheck: stockCheck
    property alias minimumStockField: minimumStock
    property alias vatField: vat
    property alias purchaseHtField: purchaseHt
    property alias purchaseTtcField: purchaseTtc
    property alias saleHtField: saleHt
    property alias saleTtcField: saleTtc
    property alias imageButton: imageEditButton
    property alias emptyImageButton: emptyImageButton
    property alias imageViewport: imageViewport
    property alias imagePanArea: imagePanArea
    property alias imageZoomInButton: imageZoomIn
    property alias imageZoomOutButton: imageZoomOut
    property alias addFamilyButton: addFamily
    property alias backButton: back
    property alias saveButton: save

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        Flickable {
            id: scroller
            Layout.fillWidth: true
            Layout.fillHeight: true
            contentWidth: Math.max(width, 920)
            contentHeight: form.implicitHeight + 24
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            ColumnLayout {
                id: form
                width: scroller.contentWidth
                spacing: 12
                anchors.top: parent.top
                anchors.topMargin: 16
                RowLayout {
                    Layout.fillWidth: true
                    Layout.leftMargin: 16
                    Layout.rightMargin: 16
                    spacing: 16
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 550
                        Layout.alignment: Qt.AlignTop
                        spacing: 12
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: generalContent.implicitHeight + 28
                            color: Colors.surface
                            radius: 6
                            border.color: Colors.border
                            ColumnLayout {
                                id: generalContent
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 14
                                Label {
                                    text: qsTr("INFORMATIONS GÉNÉRALES")
                                    color: Colors.navy
                                    font.pixelSize: 12
                                    font.bold: true
                                    Layout.fillWidth: true
                                }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    InputField {
                                        id: code
                                        label: qsTr("Code article")
                                        required: true
                                        placeholderText: qsTr("Ex : ART-1026")
                                        Layout.preferredWidth: 170
                                        trailingIcon: "refresh"
                                        trailingToolTip: qsTr("Régénérer le code")
                                    }
                                    InputField {
                                        id: designation
                                        label: qsTr("Désignation")
                                        required: true
                                        placeholderText: qsTr("Saisir la désignation complète de l'article…")
                                        Layout.fillWidth: true
                                    }
                                }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 12
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Label { text: qsTr("Famille"); font.pixelSize: 12 }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 6
                                            AzenzComboBox {
                                                id: family
                                                model: root.familyOptions
                                                placeholderText: qsTr("Sélectionner une famille…")
                                                Layout.fillWidth: true
                                            }
                                            AzenzButton {
                                                id: addFamily
                                                text: "+"
                                                tooltip: qsTr("Ajouter une famille")
                                                variant: "secondary"
                                                Layout.preferredWidth: 36
                                            }
                                        }
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 4
                                        Label { text: qsTr("Type article"); font.pixelSize: 12 }
                                        AzenzComboBox {
                                            id: articleType
                                            model: root.typeOptions
                                            currentIndex: 0
                                            Layout.fillWidth: true
                                        }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: stockContent.implicitHeight + 28
                            color: Colors.surface
                            radius: 6
                            border.color: Colors.border
                            ColumnLayout {
                                id: stockContent
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 12
                                Label {
                                    text: qsTr("GESTION DU STOCK")
                                    color: Colors.navy
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 18
                                    AzenzCheckBox {
                                        id: stockCheck
                                        text: qsTr("Suivi du stock")
                                        checked: true
                                    }
                                    Item { Layout.fillWidth: true }
                                    InputField {
                                        id: minimumStock
                                        label: qsTr("Quantité minimale de stock")
                                        inputType: "number"
                                        text: "0,00"
                                        enabled: stockCheck.checked
                                        Layout.preferredWidth: 190
                                    }
                                }
                            }
                        }
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: priceContent.implicitHeight + 28
                            color: Colors.surface
                            radius: 6
                            border.color: Colors.border
                            ColumnLayout {
                                id: priceContent
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 12
                                RowLayout {
                                    Layout.fillWidth: true
                                    Label {
                                        text: qsTr("TARIFICATION & TVA")
                                        color: Colors.navy
                                        font.pixelSize: 12
                                        font.bold: true
                                        Layout.fillWidth: true
                                    }
                                    Label { text: qsTr("TVA"); font.pixelSize: 12 }
                                    AzenzComboBox {
                                        id: vat
                                        model: root.vatOptions
                                        currentIndex: 4
                                        Layout.preferredWidth: 100
                                    }
                                }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: purchaseFields.implicitHeight + 24
                                    color: Colors.canvas
                                    border.color: Colors.border
                                    ColumnLayout {
                                        id: purchaseFields
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 8
                                        Label { text: qsTr("ACHAT"); color: Colors.textSecondary; font.bold: true; font.pixelSize: 11 }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 12
                                            InputField { id: purchaseHt; label: qsTr("Prix d'achat HT"); inputType: "currency"; Layout.fillWidth: true }
                                            InputField { id: purchaseTtc; label: qsTr("Prix d'achat TTC"); inputType: "currency"; Layout.fillWidth: true }
                                        }
                                    }
                                }
                                Rectangle {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: saleFields.implicitHeight + 24
                                    color: Colors.canvas
                                    border.color: Colors.border
                                    ColumnLayout {
                                        id: saleFields
                                        anchors.fill: parent
                                        anchors.margins: 12
                                        spacing: 8
                                        Label { text: qsTr("VENTE"); color: Colors.textSecondary; font.bold: true; font.pixelSize: 11 }
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 12
                                            InputField { id: saleHt; label: qsTr("Prix de vente HT"); inputType: "currency"; Layout.fillWidth: true }
                                            InputField { id: saleTtc; label: qsTr("Prix de vente TTC"); inputType: "currency"; Layout.fillWidth: true }
                                        }
                                    }
                                }
                            }
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        Layout.preferredWidth: 450
                        Layout.alignment: Qt.AlignTop
                        spacing: 12
                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: imageContent.implicitHeight + 28
                            color: Colors.surface
                            radius: 6
                            border.color: Colors.border
                            ColumnLayout {
                                id: imageContent
                                anchors.fill: parent
                                anchors.margins: 14
                                spacing: 12
                                Label {
                                    text: qsTr("IMAGE DE L'ARTICLE")
                                    color: Colors.navy
                                    font.pixelSize: 12
                                    font.bold: true
                                }
                                Rectangle { Layout.fillWidth: true; Layout.preferredHeight: 1; color: Colors.border }
                                Rectangle {
                                    id: imageViewport
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: width * 3 / 5
                                    color: Colors.canvas
                                    border.color: Colors.borderStrong
                                    radius: 6
                                    clip: true
                                    Item {
                                        x: 8 + root.imageOffsetX
                                        y: 8 + root.imageOffsetY
                                        width: Math.max(0, parent.width - 16)
                                        height: Math.max(0, parent.height - 16)
                                        scale: root.imageZoom
                                        transformOrigin: Item.TopLeft
                                        visible: root.imageSource !== ""
                                        Image {
                                            anchors.fill: parent
                                            source: root.imageSource
                                            fillMode: Image.PreserveAspectFit
                                        }
                                    }
                                    ColumnLayout {
                                        anchors.centerIn: parent
                                        visible: root.imageSource === ""
                                        spacing: 4
                                        Icon { name: "image"; Layout.alignment: Qt.AlignHCenter }
                                        Label {
                                            text: qsTr("Sélectionner une image")
                                            color: Colors.navy
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                        Label {
                                            text: qsTr("Formats : PNG, JPG")
                                            color: Colors.textSecondary
                                            font.pixelSize: 11
                                            Layout.alignment: Qt.AlignHCenter
                                        }
                                    }
                                    MouseArea {
                                        id: emptyImageButton
                                        anchors.fill: parent
                                        visible: root.imageSource === ""
                                        cursorShape: Qt.PointingHandCursor
                                        Accessible.name: qsTr("Sélectionner une image")
                                    }
                                    MouseArea {
                                        id: imagePanArea
                                        anchors.fill: parent
                                        visible: root.imageSource !== ""
                                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                        preventStealing: true
                                        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
                                        Accessible.name: qsTr("Déplacer l'image")
                                    }
                                    Rectangle {
                                        z: 2
                                        anchors.top: parent.top
                                        anchors.right: parent.right
                                        anchors.margins: 8
                                        width: 32
                                        height: 32
                                        radius: 4
                                        color: Colors.surface
                                        border.color: Colors.border
                                        visible: root.imageSource !== ""
                                        IconButton {
                                            id: imageEditButton
                                            anchors.fill: parent
                                            iconName: "edit"
                                            tooltip: qsTr("Modifier l'image")
                                            size: "compact"
                                        }
                                    }
                                    Rectangle {
                                        z: 2
                                        anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        anchors.margins: 8
                                        width: zoomControls.implicitWidth + 8
                                        height: 32
                                        radius: 4
                                        color: Colors.surface
                                        border.color: Colors.border
                                        visible: root.imageSource !== ""
                                        RowLayout {
                                            id: zoomControls
                                            anchors.centerIn: parent
                                            spacing: 2
                                            IconButton {
                                                id: imageZoomOut
                                                iconName: "minus"
                                                tooltip: qsTr("Réduire l'image")
                                                size: "compact"
                                                enabled: root.imageZoom > 1.0
                                            }
                                            Label {
                                                text: Math.round(root.imageZoom * 100) + " %"
                                                color: Colors.textSecondary
                                                font.pixelSize: 10
                                                horizontalAlignment: Text.AlignHCenter
                                                Layout.preferredWidth: 42
                                            }
                                            IconButton {
                                                id: imageZoomIn
                                                iconName: "add"
                                                tooltip: qsTr("Agrandir l'image")
                                                size: "compact"
                                                enabled: root.imageZoom < 5.0
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Label {
                    text: root.formError
                    visible: text !== ""
                    color: Colors.danger
                    Layout.leftMargin: 16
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
                Item { Layout.fillWidth: true }
                AzenzButton {
                    id: back
                    text: qsTr("Retour")
                    iconName: "left"
                    variant: "secondary"
                    size: "compact"
                }
                AzenzButton {
                    id: save
                    text: qsTr("Enregistrer")
                    iconName: "check"
                    size: "compact"
                    enabled: !root.busy && root.canSave
                }
            }
        }
    }
}
