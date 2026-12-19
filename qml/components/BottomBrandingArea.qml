import QtQuick

Item {
    id: root
    property bool collapsed: false
    signal logoutRequested
    implicitHeight: 56
    implicitWidth: collapsed ? 56 : 224
    Logo {
        anchors.centerIn: parent
        visible: !root.collapsed
        width: 112
        height: 28
        variant: "dark"
        opacity: 0.23
    }
    SidebarItem {
        anchors.right: parent.right
        anchors.rightMargin: root.collapsed ? 8 : 12
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 36
        collapsed: true
        text: qsTr("Déconnexion")
        iconName: "logout"
        onClicked: root.logoutRequested()
    }
}
