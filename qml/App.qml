import QtQuick
import QtQuick.Window
import QtQuick.Controls.Basic
import "../modules/login" as LoginModule
import "../modules/shell" as ShellModule
import "components"

ApplicationWindow {
    id: app

    width: 980
    height: 680
    minimumWidth: 980
    minimumHeight: 680

    visibility: Window.Maximized
    title: "Azenz"
    color: "transparent"

    flags: Qt.Window | Qt.FramelessWindowHint
    Component.onCompleted: Qt.callLater(function () {
        app.normalBounds = Qt.rect(Screen.virtualX + (Screen.width - 980) / 2,
                                   Screen.virtualY + (Screen.height - 680) / 2, 980, 680);
    })
    property bool signedIn: false
    property var salesRecords: []
    property var purchaseRecords: []
    property var paymentRecords: []
    property var stockRecords: []
    property var stockDocumentLines: []
    property var stockArticles: []
    property var clientRecords: []
    property var supplierRecords: []
    property var familyRecords: []
    property bool directoryWritesAvailable: false
    property alias sales: shell.sales
    property alias purchases: shell.purchases
    // qmllint disable unqualified
    property bool connected: typeof databaseConnectionMonitor !== "undefined"
                             && databaseConnectionMonitor.connected
    // qmllint enable unqualified
    property string currentPage: "dashboard"
    property int visibilityBeforeFullScreen: Window.Windowed
    property var normalBounds: Qt.rect(0, 0, 980, 680)
    property bool closeApproved: false
    signal salesActionRequested(string action, var records)
    signal purchaseActionRequested(string action, var records)
    signal salesDocumentValidationRequested
    signal purchaseDocumentValidationRequested
    signal paymentActionRequested(string action, var records)
    signal stockActionRequested(string action, var records)
    signal stockDocumentRequested(string action, var document)
    signal stockArticleSearchRequested(string key, string query)
    signal navigationRequested(string page)
    signal directoryActionRequested(string module, string action, var records)
    signal directorySaveRequested(string module, var record)
    onClosing: function(close) {
        if (!closeApproved && shell.hasUnsavedChanges()) {
            close.accepted = false;
            shell.requestQuit();
        }
    }
    onCurrentPageChanged: shell.currentPage = currentPage
    function rememberNormalBounds() {
        if (visibility === Window.Windowed)
            normalBounds = Qt.rect(x, y, width, height);
    }
    function restoreNormal() {
        var bounds = normalBounds;
        showNormal();
        Qt.callLater(function () {
            if (app.visibility === Window.Windowed) {
                app.x = bounds.x;
                app.y = bounds.y;
                app.width = bounds.width;
                app.height = bounds.height;
            }
        });
    }
    function toggleMaximize() {
        if (visibility === Window.Maximized || visibility === Window.FullScreen)
            restoreNormal();
        else {
            rememberNormalBounds();
            showMaximized();
        }
    }
    function toggleFullScreen() {
        if (visibility === Window.FullScreen) {
            if (visibilityBeforeFullScreen === Window.Maximized)
                showMaximized();
            else
                restoreNormal();
        } else {
            rememberNormalBounds();
            visibilityBeforeFullScreen = visibility;
            showFullScreen();
        }
    }
    Shortcut { sequence: "F11"; enabled: app.signedIn; onActivated: app.toggleFullScreen() }
    Shortcut { sequence: "Escape"; enabled: app.visibility === Window.FullScreen; onActivated: app.toggleFullScreen() }
    LoginModule.Login {
        id: login
        anchors.fill: parent
        visible: !app.signedIn
        onAuthenticated: function (username) {
            // qmllint disable unqualified
            if (typeof sessionLifecycle !== "undefined")
                sessionLifecycle.startSession();
            // qmllint enable unqualified
            shell.userName = username;
            app.signedIn = true;
        }
        onQuitRequested: {
            app.closeApproved = true;
            app.close();
        }
        onMinimizeRequested: app.showMinimized()
        onMaximizeRequested: app.toggleMaximize()
    }
    ShellModule.Shell {
        id: shell
        anchors.fill: parent
        visible: app.signedIn
        companyName: "Atlas Distribution"
        userName: "Mohammed"
        connected: app.connected
        pageData: app.salesRecords
        purchaseRows: app.purchaseRecords
        paymentRows: app.paymentRecords
        stockRows: app.stockRecords
        stockDocumentLines: app.stockDocumentLines
        stockArticles: app.stockArticles
        clientRows: app.clientRecords
        supplierRows: app.supplierRecords
        familyRows: app.familyRecords
        onPageRequested: function (page) {
            app.currentPage = page;
        }
        onSalesActionRequested: function (action, records) {
            app.salesActionRequested(action, records);
        }
        onPurchaseActionRequested: function (action, records) {
            app.purchaseActionRequested(action, records);
        }
        onSalesDocumentValidationRequested: app.salesDocumentValidationRequested()
        onPurchaseDocumentValidationRequested: app.purchaseDocumentValidationRequested()
        onPaymentActionRequested: function (action, records) {
            app.paymentActionRequested(action, records);
        }
        onStockActionRequested: function (action, records) { app.stockActionRequested(action, records); }
        onStockDocumentRequested: function (action, document) { app.stockDocumentRequested(action, document); }
        onStockArticleSearchRequested: function (key, query) { app.stockArticleSearchRequested(key, query); }
        onDirectoryActionRequested: function(module, action, records) {
            if (app.directoryWritesAvailable)
                app.directoryActionRequested(module, action, records);
            else
                unavailableDialog.open();
        }
        onDirectorySaveRequested: function(module, record) {
            if (app.directoryWritesAvailable)
                app.directorySaveRequested(module, record);
            else
                unavailableDialog.open();
        }
        onLogoutRequested: {
            shell.resetAfterLogout();
            // qmllint disable unqualified
            if (typeof sessionLifecycle !== "undefined")
                sessionLifecycle.endSession();
            // qmllint enable unqualified
            // qmllint disable unqualified
            if (typeof loginModel !== "undefined")
                loginModel.logout();
            // qmllint enable unqualified
            app.signedIn = false;
            app.currentPage = "dashboard";
            app.salesRecords = [];
            app.purchaseRecords = [];
            app.paymentRecords = [];
            app.stockRecords = [];
            app.stockDocumentLines = [];
            app.stockArticles = [];
            app.clientRecords = [];
            app.supplierRecords = [];
            app.familyRecords = [];
            login.username = "";
            login.password = "";
            login.usernameField.forceActiveFocus();
        }
        onQuitRequested: {
            app.closeApproved = true;
            app.close();
        }
        onMinimizeRequested: app.showMinimized()
        onMaximizeRequested: app.toggleMaximize()
        onFullScreenRequested: app.toggleFullScreen()
    }
    AzenzDialog {
        id: unavailableDialog
        dialogType: "information"
        title: qsTr("Données indisponibles")
        message: qsTr("Les fiches clients, fournisseurs et familles ne sont pas encore connectées aux données de l'application.")
    }
    WindowResizeHandles { anchors.fill: parent; targetWindow: app; animated: true }
}
