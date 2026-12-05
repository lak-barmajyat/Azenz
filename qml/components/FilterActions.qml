import QtQuick
import "../controls"

Item {
    id: root
    property string applyObjectName: ""
    property string resetObjectName: ""
    property alias applyButton: apply
    property alias resetButton: reset
    signal applyRequested
    signal resetRequested

    implicitWidth: 280
    implicitHeight: 30

    Row {
        anchors.fill: parent
        spacing: 8
        AzenzButton {
            id: apply
            objectName: root.applyObjectName
            width: parent.width - reset.width - parent.spacing
            height: parent.height
            text: qsTr("Appliquer")
            iconName: "filter"
            size: "compact"
            onClicked: root.applyRequested()
        }
        IconButton {
            id: reset
            objectName: root.resetObjectName
            width: 30
            height: parent.height
            iconName: "refresh"
            size: "compact"
            tooltip: qsTr("Réinitialiser les filtres")
            onClicked: root.resetRequested()
        }
    }
}
