import QtQuick
import QtQuick.Controls.Basic as C
import QtQuick.Layouts
import "../../qml/components"
import "../../qml/theme"

Rectangle {
    id: root
    property string companyName: "Atlas Distribution"
    property string userName: "Mohammed"
    property string connectionText: "Hors connexion"
    property bool connected: false
    property bool previewMode: false
    property string currentPage: "dashboard"
    property string documentPageTitle: qsTr("Nouveau document")
    property string paymentPageTitle: qsTr("Nouveau règlement")
    property string purchaseDocumentPageTitle: qsTr("Nouveau document")
    property string articlePageTitle: qsTr("Nouvel article")
    property string directoryAction: "new"
    readonly property var pageTitles: ({"dashboard": qsTr("Tableau de bord"),
                                        "sales": qsTr("Ventes"),
                                        "sales/new": qsTr("Nouveau document"),
                                        "purchases/new": qsTr("Nouveau document"),
                                        "payments": qsTr("Règlements"),
                                        "purchases": qsTr("Achats"),
                                        "stock": qsTr("Stockage"),
                                        "stock/new": qsTr("Nouveau document"),
                                        "clients": qsTr("Clients"),
                                        "clients/new": qsTr("Nouveau client"),
                                        "suppliers": qsTr("Fournisseurs"),
                                        "suppliers/new": qsTr("Nouveau fournisseur"),
                                        "articles": qsTr("Articles"),
                                        "articles/new": qsTr("Nouvel article"),
                                        "families": qsTr("Familles"),
                                        "families/new": qsTr("Nouvelle famille")})
    readonly property string pageTitle: currentPage === "clients/new"
                                        ? (directoryAction === "edit" ? qsTr("Modifier le client") : qsTr("Nouveau client"))
                                        : currentPage === "suppliers/new"
                                        ? (directoryAction === "edit" ? qsTr("Modifier le fournisseur") : qsTr("Nouveau fournisseur"))
                                        : currentPage === "families/new"
                                        ? (directoryAction === "edit" ? qsTr("Modifier la famille") : qsTr("Nouvelle famille"))
                                        : currentPage === "articles/new" ? articlePageTitle
                                        : currentPage === "sales/new" ? documentPageTitle
                                        : currentPage === "payments/edit" ? paymentPageTitle
                                        : currentPage === "purchases/new" ? purchaseDocumentPageTitle
                                        : pageTitles[currentPage] || currentPage
    readonly property string pagePath: currentPage === "clients/new" ? qsTr("Tiers  >  Clients  >  %1").arg(pageTitle)
                                     : currentPage === "suppliers/new" ? qsTr("Tiers  >  Fournisseurs  >  %1").arg(pageTitle)
                                     : currentPage === "families/new" ? qsTr("Catalogue  >  Familles  >  %1").arg(pageTitle)
                                     : currentPage === "articles/new" ? qsTr("Catalogue  >  Articles  >  %1").arg(pageTitle)
                                     : currentPage === "sales/new" ? qsTr("Documents  >  Ventes  >  %1").arg(pageTitle)
                                     : currentPage === "purchases/new" ? qsTr("Documents  >  Achats  >  %1").arg(pageTitle)
                                     : currentPage === "stock/new" ? qsTr("Documents  >  Stockage  >  %1").arg(pageTitle)
                                     : currentPage === "sales" || currentPage === "purchases" || currentPage === "stock"
                                     ? qsTr("Documents  >  ") + pageTitle
                                     : currentPage === "payments" ? qsTr("Finances  >  ") + pageTitle
                                     : currentPage === "payments/edit" ? qsTr("Finances  >  Règlements  >  %1").arg(pageTitle)
                                     : currentPage === "clients" || currentPage === "suppliers" ? qsTr("Tiers  >  ") + pageTitle
                                     : currentPage === "articles" || currentPage === "families" ? qsTr("Catalogue  >  ") + pageTitle
                                     : pageTitle
    property alias titleBar: titleBar
    property alias menuBar: titleBar.menuBar
    property alias sidebar: sidebar
    property alias contentFrame: contentFrame
    signal navigationRequested(string page)
    signal logoutRequested
    signal quitRequested
    signal minimizeRequested
    signal maximizeRequested
    signal fullScreenRequested

    color: Colors.canvas
    default property alias content: contentFrame.data

    ColumnLayout {
        anchors.fill: parent
        spacing: 0
        WindowTitleBar {
            id: titleBar
            dark: true
            showMenuBar: true
            title: "AZENZ ERP Desktop v4.2.1 Pro"
            subtitle: root.previewMode ? "| Aperçu des écrans" : ""
            Layout.fillWidth: true
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            spacing: 0
            Sidebar {
                id: sidebar
                companyName: root.companyName
                currentPage: root.currentPage
                Layout.preferredWidth: implicitWidth
                Layout.fillHeight: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.fillHeight: true
                spacing: 0
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 44
                    color: Colors.surface
                    border.color: Colors.border
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8
                        C.Label {
                            text: root.pageTitle
                            color: Colors.navy
                            font.family: Typography.latin
                            font.pixelSize: 17
                            font.weight: Font.Bold
                        }
                        C.Label {
                            text: root.pagePath
                            color: Colors.textSecondary
                            font.family: Typography.latin
                            font.pixelSize: 11
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }
                }
                Item {
                    id: contentFrame
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                }
            }
        }
        StatusBar {
            connectionState: root.connected ? "connected" : "disconnected"
            userName: root.userName
            companyName: root.companyName
            Layout.fillWidth: true
        }
    }
}
