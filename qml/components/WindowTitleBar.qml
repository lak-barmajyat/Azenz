pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import "../controls"
import "../theme"

Rectangle {
    id: root
    property bool dark: false
    property bool showMenuBar: false
    property string title: "AZENZ ERP Desktop"
    property string subtitle: ""
    property alias menuBar: menuBar
    signal minimizeRequested
    signal maximizeRequested
    signal fullScreenRequested
    signal closeRequested
    implicitHeight: dark ? 32 : 36
    color: dark ? "#091C2E" : "white"
    border.color: dark ? "#071928" : Colors.border
    Item {
        anchors.fill: parent
        DragHandler {
            target: null
            onActiveChanged: if (active && root.Window.window
                                 && root.Window.window.visibility !== Window.FullScreen)
                root.Window.window.startSystemMove()
        }
        TapHandler { onDoubleTapped: root.maximizeRequested() }
    }
    RowLayout {
        id: leading
        anchors.left: parent.left
        anchors.leftMargin: 12
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        spacing: 4
        Logo {
            variant: root.dark ? "dark" : "symbol"
            Layout.preferredWidth: 18
            Layout.preferredHeight: 18
        }
        ApplicationMenuBar {
            id: menuBar
            visible: root.showMenuBar
            dark: root.dark
            embedded: true
            Layout.preferredWidth: implicitWidth
            Layout.fillHeight: true
        }
    }
    Label {
        anchors.centerIn: parent
        width: Math.min(implicitWidth,
                        Math.max(0, parent.width - 2 * Math.max(leading.width + 20,
                                                               windowControls.width + 20)))
        text: root.title + (root.subtitle ? " " + root.subtitle : "")
        color: root.dark ? "white" : Colors.textSecondary
        font.pixelSize: 12
        font.weight: root.dark ? Font.DemiBold : Font.Normal
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
    }
    RowLayout {
        id: windowControls
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        spacing: 0
        Repeater {
            model: ["minus", "maximize", "close"]
            Rectangle {
                id: windowButton
                required property string modelData
                Layout.preferredWidth: 44
                Layout.fillHeight: true
                color: mouse.containsMouse ? (modelData === "close" ? Colors.danger : root.dark ? "#294459" : Colors.subtle) : "transparent"
                Icon {
                    anchors.centerIn: parent
                    name: windowButton.modelData === "maximize"
                          && root.Window.window
                          && root.Window.window.visibility === Window.Maximized
                          ? "restore" : windowButton.modelData
                    width: 14
                    height: 14
                    color: root.dark || (windowButton.modelData === "close" && mouse.containsMouse) ? "#CBD5E1" : Colors.textSecondary
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (windowButton.modelData === "minus")
                            root.minimizeRequested();
                        else if (windowButton.modelData === "maximize")
                            root.maximizeRequested();
                        else
                            root.closeRequested();
                    }
                }
                Accessible.role: Accessible.Button
                Accessible.name: modelData === "minus" ? qsTr("Réduire")
                                 : modelData === "maximize"
                                   ? (root.Window.window && root.Window.window.visibility === Window.Maximized
                                      ? qsTr("Restaurer") : qsTr("Agrandir"))
                                 : qsTr("Fermer")
                Accessible.onPressAction: {
                    if (modelData === "minus")
                        root.minimizeRequested();
                    else if (modelData === "maximize")
                        root.maximizeRequested();
                    else
                        root.closeRequested();
                }
            }
        }
    }
}
