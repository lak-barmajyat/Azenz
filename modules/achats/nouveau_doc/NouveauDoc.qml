import QtQuick
import "../../../qml/components"

NouveauDocView {
    id: root
    objectName: "nouveauDocScreen"
    property bool previewMode: false
    property int editingPaymentId: -1
    property string documentMode: "new"
    property int sourceDocumentId: 0
    property var loadedHeader: ({})
    property bool initializingDocument: false
    property bool opened: false
    property bool baselinePending: false
    property bool draftResolved: false
    property bool returnToPaymentEditor: false
    // Installed by the Python launcher before loading the frame.
    // qmllint disable unqualified
    readonly property var backend: typeof nouveauDocAchatsModel !== "undefined" ? nouveauDocAchatsModel : null
    // qmllint enable unqualified

    signal backRequested
    signal validationRequested
    signal saved
    signal paymentRequested(int paymentId, string category)

    suppliers: backend ? backend.suppliers : []
    documentTypes: backend ? backend.documentTypes : []
    lookupsBusy: backend ? backend.lookupsBusy : false
    codeBusy: backend ? backend.codeBusy : false
    onSupplierCodeChanged: {
        if (backend)
            supplierPicker.currentIndex = backend.supplierIndexForCode(supplierCode);
        trackDraft();
    }

    busy: backend ? backend.busy : false
    canSave: documentMode !== "edit" || (backend ? backend.hasChanges : false)
    pageTitle: documentMode === "edit" ? qsTr("Modifier le document")
               : documentMode === "duplicate" ? qsTr("Dupliquer le document")
               : qsTr("Nouveau document")
    articleSearchResults: backend ? backend.articleSearchResults : ({field: "", query: "", items: []})
    articleSearchBusy: backend ? backend.searchBusy : false
    articleRows: backend ? backend.lines : []
    paymentRows: backend ? backend.payments.map(function (payment) {
        return Object.assign({}, payment, {
            amountDisplay: root.formatMoney(payment.amount),
            allocatedDisplay: root.formatMoney(payment.allocatedAmount),
            dateDisplay: Qt.formatDate(new Date(payment.date + "T00:00:00"), "dd/MM/yyyy")
        });
    }) : []
    paymentSearchResults: {
        var result = backend ? backend.paymentSearchResults : ({field: "", query: "", items: []});
        var linkedIds = backend ? backend.payments.map(function(payment) {
            return Number(payment.paymentId || 0);
        }) : [];
        return Object.assign({}, result, {
            items: (result.items || []).filter(function(payment) {
                return linkedIds.indexOf(Number(payment.paymentId)) < 0;
            })
        });
    }
    paymentSearchBusy: backend ? backend.paymentSearchBusy : false
    paymentReferenceBusy: backend ? backend.paymentReferenceBusy : false
    computedDraft: backend ? backend.computeLine(linesTable.draft) : ({})
    computedEdit: backend ? backend.computeLine(linesTable.editDraft) : ({})
    totalHTText: formatMoney(backend ? backend.totals.ht : 0)
    totalVATText: formatMoney(backend ? backend.totals.vat : 0)
    totalTTCText: formatMoney(backend ? backend.totals.ttc : 0)
    canAddLine: backend !== null && linesTable.selectedSuggestion !== null && backend.validLine(linesTable.draft)
    canUpdateLine: backend !== null && backend.validLine(linesTable.editDraft)

    Component.onCompleted: Qt.callLater(function () {
        if (!root.opened)
            root.openDocument("new", 0);
    })

    function openDocument(action, documentId) {
        opened = true;
        draftResolved = false;
        documentMode = action === "duplicate" ? "duplicate" : action === "edit" ? "edit" : "new";
        sourceDocumentId = documentId || 0;
        loadedHeader = {};
        linesTable.finishEdit();
        initializingDocument = true;
        baselinePending = documentMode === "new";
        supplierCode = "";
        supplierPicker.currentIndex = -1;
        documentCode = "";
        documentType.currentIndex = -1;
        documentDate.value = new Date();
        documentDate.hasValue = true;
        paymentsTab.discountText = "0,00";
        clearPaymentForm();
        if (backend) {
            backend.reset();
            backend.loadLookups();
            if (sourceDocumentId > 0)
                backend.loadDocument(sourceDocumentId, documentMode === "duplicate");
        }
        Qt.callLater(function () {
            root.initializingDocument = false;
            root.trackDraft();
            if (root.activeTab === 1)
                root.preparePaymentTab();
        });
    }

    function refreshPayments() {
        if (backend && sourceDocumentId > 0)
            backend.refreshPayments(sourceDocumentId);
    }

    function headerDraft() {
        return {
            supplier: suppliers[supplierPicker.currentIndex] || null,
            code: documentCode,
            type: documentType.currentValue || "",
            date: documentDate.hasValue ? Qt.formatDate(documentDate.value, "yyyy-MM-dd") : ""
        };
    }

    function trackDraft() {
        if (!initializingDocument && backend)
            backend.updateDraftState(headerDraft());
    }

    function applyLoadedHeader() {
        if (!loadedHeader.id)
            return;
        initializingDocument = true;
        supplierCode = loadedHeader.supplierCode;
        supplierPicker.currentIndex = backend ? backend.supplierIndexForCode(loadedHeader.supplierCode) : -1;
        documentType.currentIndex = backend ? backend.documentTypeIndexForCode(loadedHeader.type) : -1;
        documentCode = documentMode === "duplicate" && backend ? backend.documentCode : loadedHeader.code;
        documentDate.value = new Date(loadedHeader.date + "T00:00:00");
        documentDate.hasValue = true;
        paymentsTab.discountText = String(loadedHeader.discount || 0);
        Qt.callLater(function () {
            root.initializingDocument = false;
            if (root.documentMode === "edit" && root.backend)
                root.backend.captureDraftBaseline(root.headerDraft());
            else
                root.trackDraft();
        });
    }

    function formatMoney(value) {
        return Number(value).toLocaleString(Qt.locale("fr_MA"), "f", 2) + qsTr(" MAD");
    }

    function validationMessage(code) {
        switch (code) {
        case "invalid_line":
            return qsTr("Choisissez un article et saisissez une quantité, un prix et une TVA valides.");
        case "invalid_payment":
            return qsTr("Saisissez la description, un montant positif et une date valide.");
        case "locked_payment":
            return qsTr("Un règlement déjà enregistré doit être modifié depuis la page Règlements.");
        case "fully_paid_document":
            return qsTr("Ce document est déjà entièrement couvert par les règlements saisis.");
        case "invalid_payment_reference":
            return qsTr("Sélectionnez le règlement trouvé ou générez une nouvelle référence.");
        case "invalid_payment_allocation":
            return qsTr("Le montant à affecter dépasse le solde du règlement ou du document.");
        case "duplicate_payment_code":
            return qsTr("Cette référence de règlement existe déjà. Générez-en une nouvelle.");
        case "invalid_article":
            return qsTr("Un article n'existe plus. Recherchez-le à nouveau avant d'enregistrer.");
        case "invalid_discount":
            return qsTr("La remise doit être comprise entre zéro et le total TTC.");
        default:
            return qsTr("Choisissez un fournisseur, renseignez le document et ajoutez au moins une ligne.");
        }
    }

    function removeLine(line) {
        if (!backend)
            return;
        backend.removeLine(line.id);
        if (linesTable.editingRowId === line.id)
            linesTable.finishEdit();
    }

    function duplicateLine(line) {
        if (backend)
            backend.addLine(line, line, -1);
    }

    function addPayment() {
        if (!backend)
            return;
        paymentsTab.paymentDate.commit();
        var values = {
            code: paymentsTab.referenceText,
            description: paymentsTab.descriptionText,
            amount: paymentsTab.amountText,
            date: paymentsTab.paymentDate.hasValue && paymentsTab.paymentDate.validationState !== "error" ? Qt.formatDate(paymentsTab.paymentDate.value, "yyyy-MM-dd") : "",
            method: paymentsTab.paymentMethod.currentText
        };
        if (paymentsTab.selectedPayment) {
            if (backend.linkPayment(values, paymentsTab.selectedPayment)) {
                clearPaymentForm();
                backend.generatePaymentReference();
            }
            return;
        }
        if (!paymentsTab.editingPayment && values.code !== backend.paymentReference) {
            errorMessage = validationMessage("invalid_payment_reference");
            return;
        }
        if (backend.addPayment(values, editingPaymentId)) {
            clearPaymentForm();
            backend.generatePaymentReference();
        }
    }

    function clearPaymentForm() {
        editingPaymentId = -1;
        paymentsTab.referenceText = "";
        paymentsTab.descriptionText = "";
        paymentsTab.amountText = "";
        paymentsTab.paymentDate.hasValue = false;
        paymentsTab.paymentDate.text = "";
        paymentsTab.paymentDate.validationState = "default";
        paymentsTab.editingPayment = false;
        paymentsTab.selectedPayment = null;
    }

    function selectPayment(payment) {
        var alreadyAllocated = paymentRows.reduce(function(sum, row) {
            return sum + Number(row.allocatedAmount || 0);
        }, 0);
        var documentRemaining = Math.max(0, Number(backend ? backend.totals.ttc : 0) - alreadyAllocated);
        paymentsTab.selectedPayment = payment;
        paymentsTab.referenceText = payment.code;
        paymentsTab.descriptionText = payment.description;
        paymentsTab.amountText = String(Math.min(Number(payment.remaining), documentRemaining));
        paymentsTab.paymentDate.value = new Date(payment.date + "T00:00:00");
        paymentsTab.paymentDate.hasValue = true;
        var index = paymentsTab.paymentMethods.indexOf(payment.method);
        paymentsTab.paymentMethod.currentIndex = index >= 0 ? index : 0;
        errorMessage = "";
    }

    function preparePaymentTab() {
        if (backend && !paymentsTab.referenceText && !paymentsTab.selectedPayment)
            backend.generatePaymentReference();
    }

    onActiveTabChanged: if (activeTab === 1)
        preparePaymentTab()

    function editPayment(payment) {
        if (payment.pendingLink)
            return;
        if (payment.persisted) {
            paymentRequested(Number(payment.paymentId), "fournisseurs");
            return;
        }
        editingPaymentId = payment.id;
        paymentsTab.referenceText = payment.code;
        paymentsTab.descriptionText = payment.description;
        paymentsTab.amountText = String(payment.amount);
        paymentsTab.paymentDate.value = new Date(payment.date + "T00:00:00");
        paymentsTab.paymentDate.hasValue = true;
        paymentsTab.paymentDate.validationState = "default";
        var index = paymentsTab.paymentMethods.indexOf(payment.method);
        paymentsTab.paymentMethod.currentIndex = index >= 0 ? index : 0;
        paymentsTab.editingPayment = true;
    }

    function removePayment(payment) {
        if (!backend)
            return;
        backend.removePayment(payment.id);
        if (editingPaymentId === payment.id)
            clearPaymentForm();
    }

    function saveDocument() {
        if (!backend)
            return;
        documentDate.commit();
        errorMessage = "";
        backend.saveDocument({
            supplier: suppliers[supplierPicker.currentIndex] || null,
            code: documentCode,
            type: documentType.currentValue,
            date: documentDate.hasValue && documentDate.validationState !== "error" ? Qt.formatDate(documentDate.value, "yyyy-MM-dd") : ""
        });
    }

    function hasUnsavedChanges() {
        if (draftResolved)
            return false;
        if (backend && !initializingDocument)
            backend.updateDraftState(headerDraft());
        if (backend && backend.hasChanges)
            return true;
        if (documentMode === "duplicate")
            return true;
        return false;
    }

    function discardUnsavedChanges() {
        draftResolved = true;
    }

    function requestBack() {
        if (hasUnsavedChanges())
            discardChanges.open();
        else
            backRequested();
    }

    Connections {
        target: root.backend
        function onLookupsChanged() {
            root.errorMessage = "";
            if (root.loadedHeader.id) {
                root.applyLoadedHeader();
            } else if (root.documentMode === "new") {
                root.documentType.currentIndex = root.documentTypes.length > 0 ? 0 : -1;
                root.backend.generateDocumentCode(root.documentType.currentValue || "");
            }
        }
        function onDocumentLoaded(header) {
            root.baselinePending = false;
            root.loadedHeader = header;
            root.applyLoadedHeader();
        }
        function onDocumentLoadFailed(code) {
            root.errorMessage = qsTr("Impossible de charger ce document. Il a peut-être été supprimé.");
        }
        function onDocumentCodeChanged() {
            if (root.documentMode === "edit")
                return;
            root.documentCode = root.backend.documentCode;
            if (root.baselinePending && root.backend.documentCode) {
                root.backend.captureDraftBaseline(root.headerDraft());
                root.baselinePending = false;
            }
            if (root.backend.documentCode)
                root.errorMessage = "";
        }
        function onCodeGenerationFailed() {
            root.errorMessage = qsTr("Impossible de générer le code du document. Vérifiez le dernier code enregistré et la connexion.");
        }
        function onLookupsFailed() {
            root.errorMessage = qsTr("Impossible de charger les fournisseurs et les types de documents. Vérifiez la connexion et rouvrez le formulaire.");
        }
        function onDataChanged() {
            root.errorMessage = "";
        }
        function onPaymentReferenceChanged() {
            if (!root.paymentsTab.selectedPayment && !root.paymentsTab.editingPayment)
                root.paymentsTab.referenceText = root.backend.paymentReference;
        }
        function onPaymentSearchFailed() {
            root.errorMessage = qsTr("Impossible de rechercher les règlements disponibles.");
        }
        function onPaymentReferenceFailed() {
            root.errorMessage = qsTr("Impossible de générer une nouvelle référence de règlement.");
        }
        function onValidationFailed(code) {
            root.errorMessage = root.validationMessage(code);
        }
        function onSearchFailed() {
            root.errorMessage = qsTr("Impossible de rechercher les articles. Vérifiez la connexion.");
        }
        function onSaveFailed(code) {
            if (code === "duplicate_code")
                root.errorMessage = qsTr("Ce code document existe déjà pour ce type. Choisissez un autre code.");
            else if (code === "preview_only")
                root.errorMessage = qsTr("L'enregistrement n'est pas disponible en mode aperçu.");
            else if (code === "service_unavailable")
                root.errorMessage = qsTr("Échec de l'enregistrement. Vos saisies sont conservées ; vérifiez la connexion et réessayez.");
            else
                root.errorMessage = root.validationMessage(code);
        }
        function onDocumentSaved(documentId, code) {
            root.errorMessage = "";
            root.documentCode = code;
            root.draftResolved = true;
            root.saved();
            saved.message = root.documentMode === "edit"
                    ? qsTr("Les modifications du document %1 ont été enregistrées.").arg(code)
                    : qsTr("Le document %1 et ses lignes ont été enregistrés en brouillon.").arg(code);
            saved.open();
        }
    }
    Connections {
        target: root.documentType
        function onCurrentValueChanged() {
            if (!root.initializingDocument && root.backend && root.documentMode !== "edit")
                root.backend.generateDocumentCode(root.documentType.currentValue || "");
            root.trackDraft();
        }
    }
    Connections {
        target: root.supplierPicker
        function onCurrentIndexChanged() {
            root.trackDraft();
        }
        function onActivated(index) {
            root.supplierCode = index >= 0 && index < root.suppliers.length ? root.suppliers[index].code || "" : "";
            root.trackDraft();
        }
    }
    Connections {
        target: root.documentCodeField
        function onTextChanged() { root.trackDraft(); }
    }
    Connections {
        target: root.documentDate
        function onDateEdited(value) { root.trackDraft(); }
        function onDateCleared() { root.trackDraft(); }
    }
    Connections {
        target: root.linesTable
        function onSearchRequested(field, query) {
            if (root.backend)
                root.backend.searchArticles(field, query);
        }
        function onAddRequested(values, suggestion) {
            if (root.backend)
                root.backend.addLine(values, suggestion || {}, -1);
        }
        function onUpdateRequested(row, values, suggestion) {
            if (root.backend && root.backend.addLine(values, suggestion, row.id))
                root.linesTable.finishEdit();
        }
        function onRemoveRequested(line) {
            root.removeLine(line);
        }
        function onContextMenuRequested(line, x, y) {
            lineMenu.targetRecord = line;
            lineMenu.popup(root.linesTable, x, y);
        }
    }
    Connections {
        target: root.paymentsTab.applyButton
        function onClicked() {
            if (root.backend)
                root.backend.applyDiscount(root.paymentsTab.discountText);
        }
    }
    Connections {
        target: root.paymentsTab.addButton
        function onClicked() {
            root.addPayment();
        }
    }
    Connections {
        target: root.paymentsTab.referenceField
        function onSearchRequested(field, query) {
            if (root.backend)
                root.backend.searchPayments(field, query, Number(root.supplierPicker.currentValue || 0));
        }
        function onSuggestionSelected(payment) { root.selectPayment(payment); }
        function onValueEdited(value) {
            if (root.paymentsTab.selectedPayment
                    && value !== root.paymentsTab.selectedPayment.code)
                root.paymentsTab.selectedPayment = null;
        }
    }
    Connections {
        target: root.paymentsTab.descriptionField
        function onSearchRequested(field, query) {
            if (root.backend)
                root.backend.searchPayments(field, query, Number(root.supplierPicker.currentValue || 0));
        }
        function onSuggestionSelected(payment) { root.selectPayment(payment); }
        function onValueEdited(value) {
            if (root.paymentsTab.selectedPayment
                    && value !== root.paymentsTab.selectedPayment.description)
                root.paymentsTab.selectedPayment = null;
        }
    }
    Connections {
        target: root.paymentsTab.regenerateButton
        function onClicked() {
            root.paymentsTab.selectedPayment = null;
            root.paymentsTab.editingPayment = false;
            root.paymentsTab.referenceText = "";
            if (root.backend)
                root.backend.generatePaymentReference();
        }
    }
    Connections {
        target: root.paymentsTab.grid
        function onRowActivated(payment) {
            root.editPayment(payment);
        }
        function onContextMenuRequested(payment, x, y) {
            paymentMenu.targetRecord = payment;
            paymentMenu.popup(root.paymentsTab.grid, x, y);
        }
    }
    Connections {
        target: root.backButton
        function onClicked() {
            root.requestBack();
        }
    }
    Connections {
        target: root.saveButton
        function onClicked() {
            root.saveDocument();
        }
    }
    Connections {
        target: root.validateButton
        function onClicked() { root.validationRequested(); }
    }
    AzenzDialog {
        id: discardChanges
        objectName: "nouveauDocAchatsDiscardChanges"
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Voulez-vous quitter sans enregistrer vos modifications ?")
        confirmText: qsTr("Quitter sans enregistrer")
        onAccepted: {
            root.draftResolved = true;
            root.backRequested();
        }
    }
    AzenzDialog {
        id: saved
        objectName: "nouveauDocSaved"
        dialogType: "information"
        title: qsTr("Document enregistré")
        confirmText: root.returnToPaymentEditor ? qsTr("Retour au règlement") : qsTr("Retour à la liste")
        onClosed: root.backRequested()
    }
    ContextMenu {
        id: lineMenu
        ContextMenuItem {
            text: qsTr("Modifier")
            iconName: "edit"
            onTriggered: root.linesTable.beginEdit(lineMenu.targetRecord)
        }
        ContextMenuItem {
            text: qsTr("Dupliquer")
            iconName: "copy"
            onTriggered: root.duplicateLine(lineMenu.targetRecord)
        }
        MenuSeparator {}
        ContextMenuItem {
            text: qsTr("Supprimer")
            iconName: "delete"
            destructive: true
            onTriggered: root.removeLine(lineMenu.targetRecord)
        }
    }
    ContextMenu {
        id: paymentMenu
        ContextMenuItem {
            text: qsTr("Modifier")
            iconName: "edit"
            onTriggered: root.editPayment(paymentMenu.targetRecord)
        }
        ContextMenuItem {
            text: qsTr("Supprimer")
            iconName: "delete"
            destructive: true
            onTriggered: root.removePayment(paymentMenu.targetRecord)
        }
    }
}
