pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as C
import "../controls"
import "../theme"

C.MenuBar {
    id: root
    property bool dark: false
    property bool embedded: false
    signal commandTriggered(string command)
    implicitHeight: 32
    function openNewMenu() {
        newMenu.popup(root, 8, root.height);
    }
    delegate: C.MenuBarItem {
        id: item
        implicitHeight: 32
        contentItem: Label {
            text: item.text
            color: root.dark ? "#E2E8F0" : Colors.text
            font.pixelSize: 12
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            color: item.highlighted || item.hovered ? root.dark ? Colors.navHover : Colors.rowHover : "transparent"
            border.color: item.visualFocus ? Colors.accent : "transparent"
            radius: 3
        }
    }
    background: Rectangle {
        color: root.embedded ? "transparent" : root.dark ? "#0B243A" : Colors.surface
    }
    DropdownMenu {
        title: qsTr("Fichier")
        DropdownMenu {
            id: newMenu
            title: qsTr("Nouveau")
            iconName: "add"
            shortcutText: "Ctrl+N"
            DropdownMenuItem {
                text: qsTr("Document de vente")
                iconName: "sales"
                onTriggered: root.commandTriggered("new-sales")
            }
            DropdownMenuItem {
                text: qsTr("Document d’achat")
                iconName: "cart"
                onTriggered: root.commandTriggered("new-purchases")
            }
            DropdownMenuItem {
                text: qsTr("Document de stock")
                iconName: "warehouse"
                onTriggered: root.commandTriggered("new-stock")
            }
            DropdownMenuItem {
                text: qsTr("Règlement client")
                iconName: "payments"
                onTriggered: root.commandTriggered("new-payment-client")
            }
            DropdownMenuItem {
                text: qsTr("Règlement fournisseur")
                iconName: "payments"
                onTriggered: root.commandTriggered("new-payment-supplier")
            }
            MenuSeparator {}
            DropdownMenuItem {
                text: qsTr("Article")
                iconName: "box"
                onTriggered: root.commandTriggered("new-article")
            }
            DropdownMenuItem {
                text: qsTr("Client")
                iconName: "users"
                onTriggered: root.commandTriggered("new-client")
            }
            DropdownMenuItem {
                text: qsTr("Fournisseur")
                iconName: "truck"
                onTriggered: root.commandTriggered("new-supplier")
            }
            DropdownMenuItem {
                text: qsTr("Famille")
                iconName: "categories"
                onTriggered: root.commandTriggered("new-family")
            }
        }
        MenuSeparator {}
        DropdownMenuItem {
            text: qsTr("Déconnexion")
            iconName: "logout"
            shortcutText: "Ctrl+Shift+L"
            onTriggered: root.commandTriggered("logout")
        }
        DropdownMenuItem {
            text: qsTr("Quitter")
            iconName: "close"
            shortcutText: "Alt+F4"
            onTriggered: root.commandTriggered("quit")
        }
    }
    Shortcut {
        sequence: "Ctrl+N"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.openNewMenu()
    }
    Shortcut {
        sequence: "Ctrl+Shift+L"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.commandTriggered("logout")
    }
    Shortcut {
        sequence: "Alt+F4"
        context: Qt.ApplicationShortcut
        enabled: root.visible
        onActivated: root.commandTriggered("quit")
    }
    DropdownMenu {
        title: qsTr("Édition")
        DropdownMenuItem {
            text: qsTr("Annuler")
            onTriggered: root.commandTriggered("undo")
        }
        DropdownMenuItem {
            text: qsTr("Rétablir")
            onTriggered: root.commandTriggered("redo")
        }
    }
    DropdownMenu {
        title: qsTr("Affichage")
        DropdownMenuItem {
            text: qsTr("Volet latéral")
            checkable: true
            checked: true
            onTriggered: root.commandTriggered("sidebar")
        }
    }
    DropdownMenu {
        title: qsTr("Outils")
        DropdownMenuItem {
            text: qsTr("Préférences")
            iconName: "settings"
            onTriggered: root.commandTriggered("settings")
        }
    }
    DropdownMenu {
        title: qsTr("Aide")
        DropdownMenuItem {
            text: qsTr("À propos d'AZENZ")
            iconName: "info"
            onTriggered: root.commandTriggered("about")
        }
    }
}
