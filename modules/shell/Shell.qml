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
    property var clientRows: []
    property var supplierRows: []
    property var familyRows: []
    property string directoryModule: ""
    property var directoryRecord: ({})
    property bool pendingDirectoryOpen: false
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
    property var pageHistory: []
    property var visitedPages: ({})
    property var lastModulePages: ({
        sales: "sales",
        purchases: "purchases",
        payments: "payments",
        stock: "stock",
        articles: "articles",
        clients: "clients",
        suppliers: "suppliers",
        families: "families"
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
    readonly property var clientList: clientListLoader.item
    readonly property var clientEditor: clientEditorLoader.item
    readonly property var supplierList: supplierListLoader.item
    readonly property var supplierEditor: supplierEditorLoader.item
    readonly property var familyList: familyListLoader.item
    readonly property var familyEditor: familyEditorLoader.item
    // qmllint disable unqualified
    readonly property var changesManager: typeof unsavedChangesManager !== "undefined"
                                          ? unsavedChangesManager : null
    // qmllint enable unqualified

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
    signal directoryActionRequested(string module, string action, var records)
    signal directorySaveRequested(string module, var record)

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
        Loader {
            id: clientListLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.clients)
            visible: root.currentPage === "clients"
            source: "../clients/liste_clients/ListeClients.qml"
            onLoaded: item.sourceRows = root.clientRows
        }
        Loader {
            id: clientEditorLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["clients/new"])
            visible: root.currentPage === "clients/new"
            source: "../clients/nouveau_client/NouveauClient.qml"
            onLoaded: root.consumeDirectoryOpen("clients")
        }
        Loader {
            id: supplierListLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.suppliers)
            visible: root.currentPage === "suppliers"
            source: "../fournisseurs/liste_fournisseurs/ListeFournisseurs.qml"
            onLoaded: item.sourceRows = root.supplierRows
        }
        Loader {
            id: supplierEditorLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["suppliers/new"])
            visible: root.currentPage === "suppliers/new"
            source: "../fournisseurs/nouveau_fournisseur/NouveauFournisseur.qml"
            onLoaded: root.consumeDirectoryOpen("suppliers")
        }
        Loader {
            id: familyListLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages.families)
            visible: root.currentPage === "families"
            source: "../familles/liste_familles/ListeFamilles.qml"
            onLoaded: item.sourceRows = root.familyRows
        }
        Loader {
            id: familyEditorLoader
            anchors.fill: parent
            active: Boolean(root.visitedPages["families/new"])
            visible: root.currentPage === "families/new"
            source: "../familles/nouvelle_famille/NouvelleFamille.qml"
            onLoaded: root.consumeDirectoryOpen("families")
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
        if (page === "clients" || page.indexOf("clients/") === 0)
            return "clients";
        if (page === "suppliers" || page.indexOf("suppliers/") === 0)
            return "suppliers";
        if (page === "families" || page.indexOf("families/") === 0)
            return "families";
        return "";
    }

    function ensurePage(page) {
        var supported = ["sales", "sales/new", "purchases", "purchases/new",
                         "payments", "payments/edit", "stock", "stock/new",
                         "articles", "articles/new", "clients", "clients/new",
                         "suppliers", "suppliers/new", "families", "families/new"];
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
        var formId = formIdForModule(module);
        return formId !== "" && editorIsDirty(editorForForm(formId));
    }

    function directoryEditor(module) {
        return module === "clients" ? clientEditor
             : module === "suppliers" ? supplierEditor
             : module === "families" ? familyEditor : null;
    }

    function resetModule(module) {
        var editor = module === "sales" ? document
                   : module === "purchases" ? purchaseDocument
                   : module === "payments" ? paymentEditor
                   : module === "stock" ? stockDocument : directoryEditor(module);
        if (editor && typeof editor.discardUnsavedChanges === "function")
            editor.discardUnsavedChanges();

        var list = module === "sales" ? sales
                 : module === "purchases" ? purchases
                 : module === "payments" ? payments
                 : module === "stock" ? stock
                 : module === "clients" ? clientList
                 : module === "suppliers" ? supplierList
                 : module === "families" ? familyList : null;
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
        var destination = lastModulePages[module] || module;
        showPage(destination);
    }

    function reinitializeModule(module) {
        if (moduleForPage(currentPage) !== module)
            return;
        if (currentPage === module) {
            refreshList(module);
            return;
        }
        var formId = formIdForModule(module);
        requestGuardedAction("reset:" + module, formId ? [formId] : []);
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

    function openDirectory(module, action, record) {
        directoryModule = module;
        directoryAction = action;
        directoryRecord = record || {};
        pendingDirectoryOpen = true;
        ensurePage(module + "/new");
        consumeDirectoryOpen(module);
        showPage(module + "/new");
    }

    function consumeDirectoryOpen(module) {
        var editor = directoryEditor(module);
        if (!pendingDirectoryOpen || directoryModule !== module || !editor)
            return;
        pendingDirectoryOpen = false;
        editor.openRecord(directoryAction, directoryRecord);
    }

    function handleDirectoryAction(module, action, records) {
        if (action === "new")
            openDirectory(module, "new", null);
        else if (action === "edit" && records.length === 1)
            openDirectory(module, "edit", records[0]);
        else
            directoryActionRequested(module, action, records);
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
                 : page === "stock" ? stock
                 : page === "articles" ? articleList
                 : page === "clients" ? clientList
                 : page === "suppliers" ? supplierList
                 : page === "families" ? familyList : null;
        if (list && typeof list.refreshList === "function")
            list.refreshList();
        else if (list && list.backend && !root.previewMode)
            list.backend.refresh();
    }

    function editorIsDirty(editor) {
        return Boolean(editor && typeof editor.hasUnsavedChanges === "function"
                       && editor.hasUnsavedChanges());
    }

    function hasUnsavedChanges() {
        return changesManager ? changesManager.hasUnsavedChanges
                              : editorIsDirty(document) || editorIsDirty(purchaseDocument)
                                || editorIsDirty(stockDocument) || editorIsDirty(paymentEditor)
                                || editorIsDirty(articleEditor) || editorIsDirty(clientEditor)
                                || editorIsDirty(supplierEditor) || editorIsDirty(familyEditor);
    }

    function requestQuit() {
        requestGuardedAction("exit", []);
    }

    function requestLogout() {
        if (hasUnsavedChanges())
            requestGuardedAction("logout", []);
        else
            logoutConfirmation.open();
    }

    function formIdForModule(module) {
        return module === "sales" ? "sales-document"
             : module === "purchases" ? "purchase-document"
             : module === "payments" ? "payment"
             : module === "stock" ? "stock-document"
             : module === "articles" ? "article"
             : module === "clients" ? "client"
             : module === "suppliers" ? "supplier"
             : module === "families" ? "family" : "";
    }

    function formIdForPage(page) {
        return page === "sales/new" ? "sales-document"
             : page === "purchases/new" ? "purchase-document"
             : page === "payments/edit" ? "payment"
             : page === "stock/new" ? "stock-document"
             : page === "articles/new" ? "article"
             : page === "clients/new" ? "client"
             : page === "suppliers/new" ? "supplier"
             : page === "families/new" ? "family" : "";
    }

    function editorForForm(formId) {
        return formId === "sales-document" ? document
             : formId === "purchase-document" ? purchaseDocument
             : formId === "payment" ? paymentEditor
             : formId === "stock-document" ? stockDocument
             : formId === "article" ? articleEditor
             : formId === "client" ? clientEditor
             : formId === "supplier" ? supplierEditor
             : formId === "family" ? familyEditor : null;
    }

    function pageForForm(formId) {
        return formId === "sales-document" ? "sales/new"
             : formId === "purchase-document" ? "purchases/new"
             : formId === "payment" ? "payments/edit"
             : formId === "stock-document" ? "stock/new"
             : formId === "article" ? "articles/new"
             : formId === "client" ? "clients/new"
             : formId === "supplier" ? "suppliers/new"
             : formId === "family" ? "families/new" : "";
    }

    function editorTitle(formId) {
        var forms = changesManager ? changesManager.affectedForms : [];
        for (var index = 0; index < forms.length; ++index)
            if (forms[index].id === formId)
                return forms[index].title;
        return formId;
    }

    function requestGuardedAction(action, formIds) {
        if (changesManager)
            changesManager.requestAction(action, formIds || []);
        else
            continueGuardedAction(action);
    }

    function continueGuardedAction(action) {
        if (action === "logout")
            logoutRequested();
        else if (action === "exit")
            quitRequested();
        else if (action.indexOf("back:") === 0)
            goBack(action.slice(5));
        else if (action.indexOf("show:") === 0)
            showPage(action.slice(5));
        else if (action.indexOf("reset:") === 0)
            resetModule(action.slice(6));
        else if (action === "new-stock") {
            stockDocument.openDocument("new", 0);
            if (!stockDocument.backend)
                stockDocument.documentRequested("new", stockDocument.draft());
        }
    }

    function handleMenuCommand(command) {
        if (command === "new-sales")
            openSalesDocument("new", 0);
        else if (command === "new-purchases")
            openPurchaseDocument("new", 0);
        else if (command === "new-stock")
            openStockDocument("new", 0);
        else if (command === "new-payment-client")
            openPayment("new", 0, "clients");
        else if (command === "new-payment-supplier")
            openPayment("new", 0, "fournisseurs");
        else if (command === "new-article")
            openArticle("new", null);
        else if (command === "new-client")
            openDirectory("clients", "new", null);
        else if (command === "new-supplier")
            openDirectory("suppliers", "new", null);
        else if (command === "new-family")
            openDirectory("families", "new", null);
        else if (command === "logout")
            requestLogout();
        else if (command === "quit")
            requestQuit();
        else if (command === "sidebar")
            sidebar.collapsed = !sidebar.collapsed;
    }

    function resetAfterLogout() {
        currentPage = "dashboard";
        visitedPages = ({});
        pageHistory = [];
        lastModulePages = ({
            sales: "sales",
            purchases: "purchases",
            payments: "payments",
            stock: "stock",
            articles: "articles",
            clients: "clients",
            suppliers: "suppliers",
            families: "families"
        });
        directoryModule = "";
        directoryRecord = ({});
        articleAction = "new";
        articleRecord = ({});
        documentAction = "new";
        documentId = 0;
        purchaseDocumentAction = "new";
        purchaseDocumentId = 0;
        stockDocumentAction = "new";
        stockDocumentId = 0;
        paymentAction = "new";
        paymentId = 0;
        paymentCategory = "clients";
        paymentEditorReturnPage = "payments";
        salesDocumentReturnPage = "sales";
        purchaseDocumentReturnPage = "purchases";
        pendingDirectoryOpen = false;
        pendingArticleOpen = false;
        pendingSalesOpen = false;
        pendingPurchaseOpen = false;
        pendingPaymentOpen = false;
        pendingStockOpen = false;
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
        function onBackRequested() { root.requestGuardedAction("back:sales", ["sales-document"]); }
        function onSaved() { root.refreshList("sales"); }
        function onValidationRequested() { root.salesDocumentValidationRequested(); }
        function onPaymentRequested(paymentId, category) {
            root.openPayment("edit", paymentId, category, "sales/new");
        }
    }
    Connections {
        target: root.purchaseDocument
        ignoreUnknownSignals: true
        function onBackRequested() { root.requestGuardedAction("back:purchases", ["purchase-document"]); }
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
        function onBackRequested() { root.requestGuardedAction("back:payments", ["payment"]); }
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
        function onBackRequested() { root.requestGuardedAction("back:stock", ["stock-document"]); }
        function onNewRequested() { root.requestGuardedAction("new-stock", ["stock-document"]); }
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
        function onBackRequested() { root.requestGuardedAction("show:articles", ["article"]); }
        function onSaveRequested(article) { root.articleSaveRequested(article); }
        function onFamilyRequested() { root.articleFamilyRequested(); }
        function onSaved() {
            if (root.articleList && root.articleList.backend)
                root.articleList.backend.refresh();
            root.showPage("articles");
        }
    }
    Connections {
        target: root.clientList
        ignoreUnknownSignals: true
        function onActionRequested(action, records) { root.handleDirectoryAction("clients", action, records); }
    }
    Connections {
        target: root.supplierList
        ignoreUnknownSignals: true
        function onActionRequested(action, records) { root.handleDirectoryAction("suppliers", action, records); }
    }
    Connections {
        target: root.familyList
        ignoreUnknownSignals: true
        function onActionRequested(action, records) { root.handleDirectoryAction("families", action, records); }
    }
    Connections {
        target: root.clientEditor
        ignoreUnknownSignals: true
        function onBackRequested() { root.requestGuardedAction("show:clients", ["client"]); }
        function onSaveRequested(record) { root.directorySaveRequested("clients", record); }
        function onSaved() {
            if (root.clientList && root.clientList.backend)
                root.clientList.backend.refresh();
            root.showPage("clients");
        }
    }
    Connections {
        target: root.supplierEditor
        ignoreUnknownSignals: true
        function onBackRequested() { root.requestGuardedAction("show:suppliers", ["supplier"]); }
        function onSaveRequested(record) { root.directorySaveRequested("suppliers", record); }
        function onSaved() {
            if (root.supplierList && root.supplierList.backend)
                root.supplierList.backend.refresh();
            root.showPage("suppliers");
        }
    }
    Connections {
        target: root.familyEditor
        ignoreUnknownSignals: true
        function onBackRequested() { root.requestGuardedAction("show:families", ["family"]); }
        function onSaveRequested(record) { root.directorySaveRequested("families", record); }
        function onSaved() {
            if (root.familyList && root.familyList.backend)
                root.familyList.backend.refresh();
            root.showPage("families");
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
    onClientRowsChanged: if (root.clientList)
        root.clientList.sourceRows = clientRows
    onSupplierRowsChanged: if (root.supplierList)
        root.supplierList.sourceRows = supplierRows
    onFamilyRowsChanged: if (root.familyList)
        root.familyList.sourceRows = familyRows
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
        function onCommandTriggered(command) { root.handleMenuCommand(command); }
    }
    Connections {
        target: root.sidebar
        function onNavigate(page) { root.navigationRequested(page); }
        function onReinitializeRequested(page) { root.reinitializeModule(page); }
        function onLogoutRequested() { root.requestLogout(); }
    }

    AzenzDialog {
        id: logoutConfirmation
        objectName: "logoutConfirmationDialog"
        dialogType: "confirmation"
        title: qsTr("Confirmer la déconnexion")
        message: qsTr("Voulez-vous vraiment vous déconnecter ?")
        supportingMessage: qsTr("Vous reviendrez à l’écran de connexion.")
        confirmText: qsTr("Se déconnecter")
        onAccepted: root.logoutRequested()
    }

    UnsavedChangesDialog {
        id: unsavedChangesDialog
        objectName: "unsavedChangesDialog"
        forms: root.changesManager ? root.changesManager.affectedForms : []
        onSaveRequested: {
            saving = true;
            errorMessage = "";
            root.changesManager.saveAndContinue();
        }
        onDiscardRequested: root.changesManager.discardAndContinue()
        onFormRequested: function(formId) { root.changesManager.goToForm(formId); }
        onCancelled: root.changesManager.cancel()
    }
    Connections {
        target: root.changesManager
        ignoreUnknownSignals: true
        function onDialogRequested() {
            unsavedChangesDialog.saving = false;
            unsavedChangesDialog.errorMessage = "";
            unsavedChangesDialog.open();
        }
        function onActionApproved(action) {
            unsavedChangesDialog.saving = false;
            unsavedChangesDialog.close();
            root.continueGuardedAction(action);
        }
        function onSaveRequested(formId) {
            var editor = root.editorForForm(formId);
            if (!editor || typeof editor.requestSave !== "function" || !editor.requestSave())
                root.changesManager.formSaveFailed(formId);
        }
        function onSaveSequenceFailed(formId) {
            unsavedChangesDialog.saving = false;
            unsavedChangesDialog.errorMessage = qsTr("L’enregistrement de « %1 » a échoué. L’action a été annulée.")
                                                 .arg(root.editorTitle(formId));
        }
        function onFocusRequested(formId) {
            var page = root.pageForForm(formId);
            if (page)
                root.showPage(page);
            unsavedChangesDialog.close();
        }
    }
}
