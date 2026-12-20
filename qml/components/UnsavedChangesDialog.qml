import QtQuick
import QtQuick.Controls.Basic as C
import QtQuick.Layouts
import "../controls"
import "../theme"

C.Dialog {
    id: root
    property var forms: []
    property int selectedIndex: 0
    property bool saving: false
    property string errorMessage: ""
    signal saveRequested
    signal discardRequested
    signal formRequested(string formId)
    signal cancelled

    width: Math.min(parent ? parent.width - 32 : 620, 620)
    x: parent ? (parent.width - width) / 2 : 0
    y: parent ? Math.max(16, (parent.height - height) / 2) : 0
    modal: true
    focus: true
    padding: 16
    margins: 16
    popupType: C.Popup.Item
    closePolicy: saving ? C.Popup.NoAutoClose : C.Popup.CloseOnEscape
    title: qsTr("Modifications non enregistrées")
    onAboutToShow: {
        selectedIndex = 0;
        errorMessage = "";
    }
    onRejected: if (!saving)
        cancelled()

    background: Rectangle {
        color: Colors.surface
        radius: 6
        border.color: Colors.borderStrong
    }
    C.Overlay.modal: Rectangle { color: Colors.scrim }

    header: Rectangle {
        implicitHeight: 44
        color: "transparent"
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 16
            anchors.rightMargin: 8
            Icon {
                name: "warning"
                color: Colors.warning
                Layout.preferredWidth: 18
                Layout.preferredHeight: 18
            }
            Label {
                text: root.title
                font.weight: Font.DemiBold
                font.pixelSize: 15
                Layout.fillWidth: true
            }
            IconButton {
                iconName: "close"
                tooltip: qsTr("Fermer")
                enabled: !root.saving
                onClicked: root.reject()
            }
        }
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Colors.border }
    }

    contentItem: ColumnLayout {
        spacing: 12
        Label {
            text: root.forms.length === 1
                  ? qsTr("Ce formulaire contient des modifications non enregistrées.")
                  : qsTr("%1 formulaires contiennent des modifications non enregistrées.").arg(root.forms.length)
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
        ColumnLayout {
            spacing: 4
            Layout.fillWidth: true
            Repeater {
                model: root.forms
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 4
                    color: index === root.selectedIndex ? Colors.tint("info") : Colors.canvas
                    border.color: index === root.selectedIndex ? Colors.info : Colors.border
                    Label {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: modelData.title
                        font.weight: index === root.selectedIndex ? Font.DemiBold : Font.Normal
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !root.saving
                        onClicked: root.selectedIndex = index
                    }
                }
            }
        }
        Label {
            visible: root.errorMessage !== ""
            text: root.errorMessage
            color: Colors.danger
            wrapMode: Text.WordWrap
            Layout.fillWidth: true
        }
    }

    footer: Item {
        implicitHeight: 72
        RowLayout {
            anchors.right: parent.right
            anchors.rightMargin: 16
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
            AzenzButton {
                text: qsTr("Annuler")
                variant: "secondary"
                enabled: !root.saving
                onClicked: root.reject()
            }
            AzenzButton {
                text: qsTr("Aller au formulaire")
                variant: "secondary"
                enabled: !root.saving && root.forms.length > 0
                onClicked: root.formRequested(root.forms[root.selectedIndex].id)
            }
            AzenzButton {
                text: qsTr("Ignorer les modifications")
                variant: "danger"
                enabled: !root.saving
                onClicked: root.discardRequested()
            }
            AzenzButton {
                text: root.saving ? qsTr("Enregistrement…") : qsTr("Enregistrer")
                loading: root.saving
                enabled: !root.saving
                onClicked: root.saveRequested()
            }
        }
    }
}
