import QtQuick
import "../../qml/components"

ShellView {
    id: root
    property var pageData: []
    property var purchaseRows: []
    property var paymentRows: []
    property var stockRows: []
    property var stockDocumentLines: []
    property var stockArticles: []
    property var articleRows: []
    property var articleFamilies: []
    property string articleAction: "new"
    property var articleRecord: ({})
    property bool pendingArticleOpen: false
    property string documentAction: "new"
    property int documentId: 0
    property string purchaseDocumentAction: "new"
    property int purchaseDocumentId: 0
    property string stockDocumentAction: "new"
    property int stockDocumentId: 0
    property string paymentAction: "new"
    property int paymentId: 0
    property string paymentCategory: "clients"
    property string paymentEditorReturnPage: "payments"
    property string pendingModuleReset: ""
    property var pageHistory: []
    property var visitedPages: ({})
    property var lastModulePages: ({
        sales: "sales",
        purchases: "purchases",
        payments: "payments",
        stock: "stock"
    })
    property bool pendingSalesOpen: false
    property bool pendingPurchaseOpen: false
    property bool pendingPaymentOpen: false
    property bool pendingStockOpen: false
    property string salesDocumentReturnPage: "sales"
    property string purchaseDocumentReturnPage: "purchases"

    documentPageTitle: documentAction === "edit" ? qsTr("Modifier le document")
                       : documentAction === "duplicate" ? qsTr("Dupliquer le document")
                       : qsTr("Nouveau document")
    paymentPageTitle: paymentAction === "edit" ? qsTr("Modifier le règlement")
                      : paymentAction === "duplicate" ? qsTr("Dupliquer le règlement")
                      : qsTr("Nouveau règlement")
    purchaseDocumentPageTitle: purchaseDocumentAction === "edit" ? qsTr("Modifier le document")
                               : purchaseDocumentAction === "duplicate" ? qsTr("Dupliquer le document")
                               : qsTr("Nouveau document")

    readonly property var sales: salesLoader.item
    readonly property var purchases: purchasesLoader.item
    readonly property var document: documentLoader.item
    readonly property var purchaseDocument: purchaseDocumentLoader.item
    readonly property var payments: paymentsLoader.item
    readonly property var paymentEditor: paymentEditorLoader.item
    readonly property var stock: stockLoader.item
    readonly property var stockDocument: stockDocumentLoader.item
    readonly property var articleList: articlesLoader.item
    readonly property var articleEditor: articleEditorLoader.item

    signal pageRequested(string page)
    signal salesActionRequested(string action, var records)
    signal purchaseActionRequested(string action, var records)
    signal salesDocumentValidationRequested
    signal purchaseDocumentValidationRequested
    signal paymentActionRequested(string action, var records)
    signal stockActionRequested(string action, var records)
    signal stockDocumentRequested(string action, var document)
    signal stockArticleSearchRequested(string key, string query)
    signal articleActionRequested(string action, var records)
    signal articleSaveRequested(var article)
    signal articleFamilyRequested

    articlePageTitle: articleAction === "edit" ? qsTr("Modifier l'article") : qsTr("Nouvel article")

    Item {
        anchors.fill: root.contentFrame

        Loader {
            id: salesLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.sales)
            visible: root.currentPage === "sales"
            source: "../ventes/liste_ventes/ListeVentes.qml"
            onLoaded: {
                item.previewMode = root.previewMode;
                item.sourceRows = root.pageData;
            }
        }
        Loader {
            id: purchasesLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.purchases)
            visible: root.currentPage === "purchases"
            source: "../achats/liste_achats/ListeAchats.qml"
            onLoaded: {
                item.previewMode = root.previewMode;
                item.sourceRows = root.purchaseRows;
            }
        }
        Loader {
            id: documentLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["sales/new"])
            visible: root.currentPage === "sales/new"
            source: "../ventes/nouveau_doc/NouveauDoc.qml"
            onLoaded: {
                item.previewMode = root.previewMode;
                root.consumeSalesOpen();
            }
        }
        Loader {
            id: purchaseDocumentLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["purchases/new"])
            visible: root.currentPage === "purchases/new"
            source: "../achats/nouveau_doc/NouveauDoc.qml"
            onLoaded: {
                item.previewMode = root.previewMode;
                root.consumePurchaseOpen();
            }
        }
        Loader {
            id: paymentsLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.payments)
            visible: root.currentPage === "payments"
            source: "../reglements/liste_reglements/ListeReglements.qml"
            onLoaded: {
                item.sourceRows = root.paymentRows;
                item.previewMode = root.previewMode;
            }
        }
        Loader {
            id: paymentEditorLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["payments/edit"])
            visible: root.currentPage === "payments/edit"
            source: "../reglements/nouveau_reglement/NouveauReglement.qml"
            onLoaded: root.consumePaymentOpen()
        }
        Loader {
            id: stockLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.stock)
            visible: root.currentPage === "stock"
            source: "../stockage/liste_stock/ListeStock.qml"
            onLoaded: {
                item.sourceRows = root.stockRows;
                item.previewMode = root.previewMode;
            }
        }
        Loader {
            id: stockDocumentLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["stock/new"])
            visible: root.currentPage === "stock/new"
            source: "../stockage/nouveau_document/NouveauDocument.qml"
            onLoaded: {
                item.previewMode = root.previewMode;
                if (root.previewMode) {
                    item.sourceRows = root.stockDocumentLines;
                    item.articles = root.stockArticles;
                }
                root.consumeStockOpen();
            }
        }
        Loader {
            id: articlesLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.articles)
            visible: root.currentPage === "articles"
            source: "../articles/liste_articles/ListeArticles.qml"
            onLoaded: {
                item.sourceRows = root.articleRows;
                item.sourceFamilies = root.articleFamilies;
            }
        }
        Loader {
            id: articleEditorLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["articles/new"])
            visible: root.currentPage === "articles/new"
            source: "../articles/nouvel_article/NouvelArticle.qml"
            onLoaded: {
                if (root.previewMode)
                    item.familyOptions = root.articleFamilies.map(function(family) {
                        return {text: family.name, value: family.id};
                    });
                root.consumeArticleOpen();
            }
        }
    }

    function moduleForPage(page) {
        if (page === "sales" || page.indexOf("sales/") === 0)
            return "sales";
        if (page === "purchases" || page.indexOf("purchases/") === 0)
            return "purchases";
        if (page === "payments" || page.indexOf("payments/") === 0)
            return "payments";
        if (page === "stock" || page.indexOf("stock/") === 0)
            return "stock";
        if (page === "articles" || page.indexOf("articles/") === 0)
            return "articles";
        return "";
    }

    function ensurePage(page) {
        var supported = ["sales", "sales/new", "purchases", "purchases/new",
                         "payments", "payments/edit", "stock", "stock/new",
                         "articles", "articles/new"];
        if (supported.indexOf(page) < 0 || visitedPages[page])
            return;
        var next = Object.assign({}, visitedPages);
        next[page] = true;
        visitedPages = next;
    }

    function rememberPage(page) {
        var module = moduleForPage(page);
        if (!module)
            return;
        var next = Object.assign({}, lastModulePages);
        next[module] = page;
        lastModulePages = next;
    }

    function showPage(page, recordHistory) {
        if (!page || page === currentPage)
            return;
        if (recordHistory !== false && currentPage) {
            var history = pageHistory.slice();
            if (!history.length || history[history.length - 1] !== currentPage)
                history.push(currentPage);
            pageHistory = history;
        }
        ensurePage(page);
        rememberPage(page);
        currentPage = page;
        pageRequested(page);
    }

    function goBack(fallbackPage) {
        var leavingPage = currentPage;
        var history = pageHistory.slice();
        var destination = "";
        while (history.length > 0 && !destination) {
            var candidate = history.pop();
            if (candidate !== leavingPage)
                destination = candidate;
        }
        while (history.length > 0 && history[history.length - 1] === leavingPage)
            history.pop();
        pageHistory = history;
        showPage(destination || fallbackPage, false);
    }

    function moduleHasUnsavedChanges(module) {
        if (module === "sales")
            return editorIsDirty(document);
        if (module === "purchases")
            return editorIsDirty(purchaseDocument);
        if (module === "payments")
            return editorIsDirty(paymentEditor);
        if (module === "stock")
            return editorIsDirty(stockDocument);
        return false;
    }

    function resetModule(module) {
        var editor = module === "sales" ? document
                   : module === "purchases" ? purchaseDocument
                   : module === "payments" ? paymentEditor
                   : module === "stock" ? stockDocument : null;
        if (editor && typeof editor.discardUnsavedChanges === "function")
            editor.discardUnsavedChanges();

        var list = module === "sales" ? sales
                 : module === "purchases" ? purchases
                 : module === "payments" ? payments
                 : module === "stock" ? stock : null;
        if (list && typeof list.resetFilters === "function")
            list.resetFilters();

        pageHistory = pageHistory.filter(function(page) {
            return moduleForPage(page) !== module;
        });
        var next = Object.assign({}, lastModulePages);
        next[module] = module;
        lastModulePages = next;
        showPage(module, false);
    }

    function navigateModule(module) {
        if (moduleForPage(currentPage) === module)
            return;
        showPage(lastModulePages[module] || module);
    }

    function reinitializeModule(module) {
        if (moduleForPage(currentPage) !== module)
            return;
        if (moduleHasUnsavedChanges(module)) {
            pendingModuleReset = module;
            resetModuleWarning.open();
        } else {
            resetModule(module);
        }
    }

    function openSalesDocument(action, id, returnPage) {
        documentAction = action;
        documentId = id;
        salesDocumentReturnPage = returnPage || "sales";
        pendingSalesOpen = true;
        ensurePage("sales/new");
        consumeSalesOpen();
        showPage("sales/new");
    }

    function consumeSalesOpen() {
        if (!pendingSalesOpen || !document)
            return;
        pendingSalesOpen = false;
        document.returnToPaymentEditor = salesDocumentReturnPage === "payments/edit";
        document.openDocument(documentAction, documentId);
    }

    function openPurchaseDocument(action, id, returnPage) {
        purchaseDocumentAction = action;
        purchaseDocumentId = id;
        purchaseDocumentReturnPage = returnPage || "purchases";
        pendingPurchaseOpen = true;
        ensurePage("purchases/new");
        consumePurchaseOpen();
        showPage("purchases/new");
    }

    function consumePurchaseOpen() {
        if (!pendingPurchaseOpen || !purchaseDocument)
            return;
        pendingPurchaseOpen = false;
        purchaseDocument.returnToPaymentEditor = purchaseDocumentReturnPage === "payments/edit";
        purchaseDocument.openDocument(purchaseDocumentAction, purchaseDocumentId);
    }

    function openPayment(action, id, category, returnPage) {
        paymentAction = action;
        paymentId = id;
        paymentCategory = category;
        paymentEditorReturnPage = returnPage || "payments";
        pendingPaymentOpen = true;
        ensurePage("payments/edit");
        consumePaymentOpen();
        showPage("payments/edit");
    }

    function consumePaymentOpen() {
        if (!pendingPaymentOpen || !paymentEditor)
            return;
        pendingPaymentOpen = false;
        paymentEditor.openPayment(paymentAction, paymentId, paymentCategory);
    }

    function openStockDocument(action, id) {
        stockDocumentAction = action;
        stockDocumentId = id;
        pendingStockOpen = true;
        ensurePage("stock/new");
        consumeStockOpen();
        showPage("stock/new");
    }

    function openArticle(action, record) {
        articleAction = action;
        articleRecord = record || {};
        pendingArticleOpen = true;
        ensurePage("articles/new");
        consumeArticleOpen();
        showPage("articles/new");
    }

    function consumeArticleOpen() {
        if (!pendingArticleOpen || !articleEditor)
            return;
        pendingArticleOpen = false;
        articleEditor.openArticle(articleAction, articleRecord);
    }

    function consumeStockOpen() {
        if (!pendingStockOpen || !stockDocument)
            return;
        pendingStockOpen = false;
        stockDocument.openDocument(stockDocumentAction, stockDocumentId);
    }

    function refreshList(page) {
        var list = page === "sales" ? sales
                 : page === "purchases" ? purchases
                 : page === "payments" ? payments
                 : page === "stock" ? stock : null;
        if (list && list.backend && !root.previewMode)
            list.backend.refresh();
    }

    function editorIsDirty(editor) {
        return Boolean(editor && typeof editor.hasUnsavedChanges === "function"
                       && editor.hasUnsavedChanges());
    }

    function hasUnsavedChanges() {
        return editorIsDirty(document) || editorIsDirty(purchaseDocument)
                || editorIsDirty(stockDocument)
                || editorIsDirty(paymentEditor)
                || editorIsDirty(articleEditor);
    }

    function requestQuit() {
        if (hasUnsavedChanges())
            closeWarning.open();
        else
            quitRequested();
    }

    Connections {
        target: root.sales
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("dashboard"); }
        function onActionRequested(action, records) {
            if (action === "new")
                root.openSalesDocument("new", 0);
            else if (["edit", "open", "duplicate"].indexOf(action) >= 0 && records.length === 1)
                root.openSalesDocument(action === "duplicate" ? "duplicate" : "edit", records[0].id);
            else
                root.salesActionRequested(action, records);
        }
    }
    Connections {
        target: root.purchases
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("dashboard"); }
        function onActionRequested(action, records) {
            if (action === "new")
                root.openPurchaseDocument("new", 0);
            else if (["edit", "open", "duplicate"].indexOf(action) >= 0 && records.length === 1)
                root.openPurchaseDocument(action === "duplicate" ? "duplicate" : "edit", records[0].id);
            else
                root.purchaseActionRequested(action, records);
        }
    }
    Connections {
        target: root.document
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("sales"); }
        function onSaved() { root.refreshList("sales"); }
        function onValidationRequested() { root.salesDocumentValidationRequested(); }
        function onPaymentRequested(paymentId, category) {
            root.openPayment("edit", paymentId, category, "sales/new");
        }
    }
    Connections {
        target: root.purchaseDocument
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("purchases"); }
        function onSaved() { root.refreshList("purchases"); }
        function onValidationRequested() { root.purchaseDocumentValidationRequested(); }
        function onPaymentRequested(paymentId, category) {
            root.openPayment("edit", paymentId, category, "purchases/new");
        }
    }
    Connections {
        target: root.payments
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("dashboard"); }
        function onActionRequested(action, records) {
            if (action === "new")
                root.openPayment("new", 0, root.payments.category);
            else if (["edit", "duplicate"].indexOf(action) >= 0 && records.length === 1)
                root.openPayment(action, records[0].id, records[0].category);
            else
                root.paymentActionRequested(action, records);
        }
    }
    Connections {
        target: root.paymentEditor
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("payments"); }
        function onSaved() {
            root.refreshList("payments");
            if (root.paymentEditorReturnPage === "sales/new" && root.document)
                root.document.refreshPayments();
            else if (root.paymentEditorReturnPage === "purchases/new" && root.purchaseDocument)
                root.purchaseDocument.refreshPayments();
        }
        function onDocumentRequested(documentId, category) {
            if (category === "fournisseurs")
                root.openPurchaseDocument("edit", documentId, "payments/edit");
            else
                root.openSalesDocument("edit", documentId, "payments/edit");
        }
    }
    Connections {
        target: root.stock
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("dashboard"); }
        function onActionRequested(action, records) {
            if (action === "new")
                root.openStockDocument("new", 0);
            else if (["edit", "open", "duplicate"].indexOf(action) >= 0 && records.length === 1)
                root.openStockDocument(action === "duplicate" ? "duplicate" : "edit", records[0].id);
            else
                root.stockActionRequested(action, records);
        }
    }
    Connections {
        target: root.stockDocument
        ignoreUnknownSignals: true
        function onBackRequested() { root.goBack("stock"); }
        function onSaved() { root.refreshList("stock"); }
        function onDocumentRequested(action, document) { root.stockDocumentRequested(action, document); }
        function onArticleSearchRequested(key, query) { root.stockArticleSearchRequested(key, query); }
    }
    Connections {
        target: root.articleList
        ignoreUnknownSignals: true
        function onActionRequested(action, records) {
            if (action === "new")
                root.openArticle("new", null);
            else if (action === "edit" && records.length === 1)
                root.openArticle("edit", records[0]);
            else
                root.articleActionRequested(action, records);
        }
    }
    Connections {
        target: root.articleEditor
        ignoreUnknownSignals: true
        function onBackRequested() { root.showPage("articles"); }
        function onSaveRequested(article) { root.articleSaveRequested(article); }
        function onFamilyRequested() { root.articleFamilyRequested(); }
        function onSaved() {
            if (root.articleList && root.articleList.backend)
                root.articleList.backend.refresh();
            root.showPage("articles");
        }
    }

    onPageDataChanged: if (root.sales)
        root.sales.sourceRows = pageData
    onPurchaseRowsChanged: if (root.purchases)
        root.purchases.sourceRows = purchaseRows
    onPaymentRowsChanged: if (root.payments)
        root.payments.sourceRows = paymentRows
    onStockRowsChanged: if (root.stock)
        root.stock.sourceRows = stockRows
    onStockDocumentLinesChanged: if (root.stockDocument)
        root.stockDocument.sourceRows = stockDocumentLines
    onStockArticlesChanged: if (root.stockDocument)
        root.stockDocument.articles = stockArticles
    onArticleRowsChanged: if (root.articleList)
        root.articleList.sourceRows = articleRows
    onArticleFamiliesChanged: {
        if (root.articleList)
            root.articleList.sourceFamilies = articleFamilies;
        if (root.previewMode && root.articleEditor)
            root.articleEditor.familyOptions = articleFamilies.map(function(family) {
                return {text: family.name, value: family.id};
            });
    }
    onCurrentPageChanged: {
        ensurePage(currentPage);
        rememberPage(currentPage);
    }
    onNavigationRequested: function(page) {
        navigateModule(page);
    }

    Connections {
        target: root.titleBar
        function onCloseRequested() { root.requestQuit(); }
        function onMinimizeRequested() { root.minimizeRequested(); }
        function onMaximizeRequested() { root.maximizeRequested(); }
        function onFullScreenRequested() { root.fullScreenRequested(); }
    }
    Connections {
        target: root.menuBar
        function onCommandTriggered(command) {
            if (command === "quit")
                root.requestQuit();
            else if (command === "sidebar")
                root.sidebar.collapsed = !root.sidebar.collapsed;
        }
    }
    Connections {
        target: root.sidebar
        function onNavigate(page) { root.navigationRequested(page); }
        function onReinitializeRequested(page) { root.reinitializeModule(page); }
    }

    AzenzDialog {
        id: resetModuleWarning
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Revenir à la liste et réinitialiser ce module ?")
        supportingMessage: qsTr("Les modifications non enregistrées seront perdues.")
        confirmText: qsTr("Réinitialiser")
        onAccepted: {
            var module = root.pendingModuleReset;
            root.pendingModuleReset = "";
            root.resetModule(module);
        }
        onRejected: root.pendingModuleReset = ""
    }

    AzenzDialog {
        id: closeWarning
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Des documents ouverts contiennent des modifications non enregistrées.")
        supportingMessage: qsTr("Voulez-vous fermer l’application et perdre ces modifications ?")
        confirmText: qsTr("Fermer sans enregistrer")
        onAccepted: root.quitRequested()
    }
}
