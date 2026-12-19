import QtQuick
import "../../modules/login" as LoginModule
import "../../modules/shell" as ShellModule
import "../../modules/ventes/liste_ventes/SalesSample.js" as Sample
import "../../modules/stockage/StockSample.js" as StockSample
import "DirectorySample.js" as DirectorySample
import "../components"

Item {
    id: root
    width: 1600
    height: 1000
    property string screen: "login"
    property var clientRows: DirectorySample.clients.slice()
    property var supplierRows: DirectorySample.suppliers.slice()
    property var familyRows: DirectorySample.families.slice()
    onScreenChanged: if (screen !== "login")
        shell.currentPage = screen === "ventes" ? "sales"
                            : screen === "new-document" ? "sales/new" : screen
    signal closeRequested
    signal minimizeRequested
    signal maximizeRequested
    signal fullScreenRequested
    LoginModule.Login {
        id: login
        objectName: "loginScreen"
        anchors.fill: parent
        visible: root.screen === "login"
        previewMode: true
        onAuthenticated: function (username) {
            shell.userName = username;
            root.screen = "ventes";
        }
        onQuitRequested: root.closeRequested()
        onMinimizeRequested: root.minimizeRequested()
        onMaximizeRequested: root.maximizeRequested()
    }
    ShellModule.Shell {
        id: shell
        objectName: "previewShell"
        anchors.fill: parent
        visible: root.screen !== "login"
        previewMode: true
        currentPage: root.screen === "ventes" ? "sales"
                     : root.screen === "new-document" ? "sales/new"
                     : root.screen === "login" ? "dashboard" : root.screen
        pageData: Sample.rows
        stockRows: StockSample.documents
        stockDocumentLines: StockSample.lines
        stockArticles: StockSample.articles
        clientRows: root.clientRows
        supplierRows: root.supplierRows
        familyRows: root.familyRows
        connected: false
        onQuitRequested: root.closeRequested()
        onLogoutRequested: {
            shell.resetAfterLogout();
            root.screen = "login";
        }
        onMinimizeRequested: root.minimizeRequested()
        onMaximizeRequested: root.maximizeRequested()
        onFullScreenRequested: root.fullScreenRequested()
        onPageRequested: function (page) {
            root.screen = page === "sales" ? "ventes"
                          : page === "sales/new" ? "new-document" : page;
            if (["sales", "sales/new", "payments", "dashboard", "stock", "stock/new",
                 "clients", "clients/new", "suppliers", "suppliers/new", "families", "families/new"].indexOf(page) < 0)
                notices.show(qsTr("Navigation : %1").arg(page),
                             qsTr("Ce module n'est pas inclus dans cet aperçu."), "info");
        }
        onDirectoryActionRequested: function(module, action, records) {
            var key = module === "clients" ? "clientRows"
                    : module === "suppliers" ? "supplierRows" : "familyRows";
            if (action === "refresh") {
                root[key] = (module === "clients" ? DirectorySample.clients
                           : module === "suppliers" ? DirectorySample.suppliers
                           : DirectorySample.families).slice();
                notices.show(qsTr("Aperçu actualisé"), qsTr("Les données d'exemple ont été restaurées."));
                return;
            }
            if (action !== "delete")
                return;
            var ids = records.map(function(record) { return record.id; });
            root[key] = root[key].filter(function(record) { return ids.indexOf(record.id) < 0; });
            notices.show(qsTr("Aperçu : suppression"), qsTr("Les données d'exemple ont été modifiées en mémoire."));
        }
        onDirectorySaveRequested: function(module, record) {
            var key = module === "clients" ? "clientRows"
                    : module === "suppliers" ? "supplierRows" : "familyRows";
            var rows = root[key].slice();
            var value = Object.assign({}, record);
            delete value.mode;
            if (value.id === null || value.id === undefined)
                value.id = rows.reduce(function(maximum, row) { return Math.max(maximum, row.id); }, 0) + 1;
            var index = rows.findIndex(function(row) { return row.id === value.id; });
            if (index >= 0)
                rows[index] = value;
            else
                rows.push(value);
            root[key] = rows;
            var editor = shell.directoryEditor(module);
            if (editor)
                editor.markSaved();
            notices.show(qsTr("Aperçu enregistré"), qsTr("Les données d'exemple ont été modifiées en mémoire."));
        }
        onSalesActionRequested: function (action, records) {
            if (action === "delete") {
                var ids = records.map(function (row) {
                    return row.id;
                });
                shell.pageData = shell.pageData.filter(function (row) {
                    return ids.indexOf(row.id) < 0;
                });
                notices.show(qsTr("Aperçu : suppression"), qsTr("Les données d'exemple ont été modifiées en mémoire."));
            } else if (action === "refresh") {
                shell.pageData = Sample.rows.slice();
                notices.show(qsTr("Aperçu actualisé"), qsTr("Les données d'exemple ont été restaurées."));
            } else
                notices.show(qsTr("Action demandée : %1").arg(action),
                             qsTr("À connecter au service métier. Aucun document réel n'est modifié."), "info");
        }
        onPaymentActionRequested: function (action, records) {
            notices.show(qsTr("Action règlement : %1").arg(action),
                         qsTr("Aperçu local : aucun règlement réel n'a été modifié."), "info");
        }
        onStockActionRequested: function (action, records) {
            notices.show(qsTr("Action stock : %1").arg(action),
                         qsTr("Aperçu local : aucun document réel n'a été modifié."), "info");
        }
        onStockDocumentRequested: function (action, document) {
            notices.show(qsTr("Document stock : %1").arg(action),
                         qsTr("Aperçu local : document non enregistré."), "info");
        }
        onSalesDocumentValidationRequested: notices.show(
            qsTr("Validation vente demandée"), qsTr("Aperçu local : aucun document réel n'a été validé."), "info")
        onPurchaseDocumentValidationRequested: notices.show(
            qsTr("Validation achat demandée"), qsTr("Aperçu local : aucun document réel n'a été validé."), "info")
    }
    ToastHost {
        id: notices
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 20
        anchors.topMargin: 70
    }
}
