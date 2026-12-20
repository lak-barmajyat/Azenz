import QtQuick
import "../../../qml/components"

NouveauReglementView {
    id: root
    property string editorAction: "new"
    property int paymentId: 0
    property string category: "clients"
    property bool loadingFields: false
    property bool financialFieldsLocked: false
    property bool readOnlyPayment: false
    property var allocations: []
    property string generatedCode: ""
    // qmllint disable unqualified
    readonly property var backend: typeof nouveauReglementModel !== "undefined" ? nouveauReglementModel : null
    // qmllint enable unqualified
    readonly property int selectedTierId: Number(tierPicker.currentValue || 0)
    readonly property var eligibleDocuments: backend ? backend.documents.filter(function(option) {
        return Number(option.tierId) === root.selectedTierId
               && !root.allocations.some(function(row) { return row.documentId === option.value; });
    }) : []
    readonly property real paymentAmount: numberValue(amountField.text)
    readonly property real allocatedAmount: allocations.reduce(function(sum, row) {
        return sum + Number(row.amount || 0);
    }, 0)
    readonly property real unallocatedAmount: Math.max(0, paymentAmount - allocatedAmount)

    signal backRequested
    signal saved(int paymentId, string code)
    signal documentRequested(int documentId, string category)

    function hasUnsavedChanges() {
        return backend ? backend.dirty : false;
    }

    function discardUnsavedChanges() {
        dirtyBinding.discardChanges();
    }

    busy: backend ? backend.busy : false
    canSave: backend ? backend.dirty : false
    financialLocked: financialFieldsLocked
    paymentReadOnly: readOnlyPayment
    tierOptions: backend ? backend.tiers : []
    documentOptions: eligibleDocuments
    allocationRows: allocations
    paymentTotalText: formatMoney(paymentAmount)
    allocatedTotalText: formatMoney(allocatedAmount)
    unallocatedTotalText: formatMoney(unallocatedAmount)
    allocationWarning: allocatedAmount > 0 && unallocatedAmount > 0
                       ? qsTr("Ce règlement est partiellement affecté : %1 reste disponible.").arg(formatMoney(unallocatedAmount))
                       : ""
    function openPayment(action, id, paymentCategory) {
        editorAction = action;
        paymentId = id;
        category = paymentCategory;
        errorMessage = "";
        if (backend)
            backend.openPayment(action, id, paymentCategory);
    }

    function indexForValue(model, value) {
        for (var i = 0; i < model.length; ++i)
            if (Number(model[i].value) === Number(value)) return i;
        return -1;
    }

    function indexForText(model, value) {
        return model.indexOf(value);
    }

    function dirtyDraft() {
        var normalizedAllocations = allocations.map(function(allocation) {
            return {
                documentId: Number(allocation.documentId || 0),
                amount: currencyUnits(allocation.amount)
            };
        }).sort(function(left, right) {
            return left.documentId - right.documentId;
        });
        return {
            id: paymentId,
            automaticCode: editorAction !== "edit" && codeField.text.trim() === generatedCode,
            code: codeField.text.trim(),
            tierId: Number(tierPicker.currentValue || 0),
            date: dateField.hasValue ? Qt.formatDate(dateField.value, "yyyy-MM-dd") : "",
            mode: modePicker.currentText,
            status: statusPicker.currentText,
            amount: currencyUnits(amountField.text),
            reference: referenceField.text.trim(),
            description: descriptionField.text.trim(),
            allocations: normalizedAllocations
        };
    }

    function captureDraftBaseline() {
        dirtyBinding.captureBaseline();
    }

    function refreshDirty() {
        if (!loadingFields && backend)
            backend.updateDraft(dirtyDraft());
    }

    function markDirty() {
        refreshDirty();
    }

    function numberValue(value) {
        if (typeof value === "number")
            return isFinite(value) ? value : 0;
        var normalized = String(value || "").trim().replace(/[\s\u00a0\u202f]/g, "");
        if (!normalized)
            return 0;
        if (normalized.indexOf(",") >= 0)
            normalized = normalized.replace(/\./g, "").replace(",", ".");
        var parsed = Number(normalized);
        return isFinite(parsed) ? parsed : 0;
    }

    function currencyUnits(value) {
        return Math.round(numberValue(value) * 100);
    }

    function exceedsCurrencyBalance(value, balance) {
        return currencyUnits(value) > currencyUnits(balance);
    }

    function boundedAllocation(value, documentBalance, paymentBalance) {
        return Math.min(
            numberValue(value), numberValue(documentBalance), numberValue(paymentBalance)
        );
    }

    function formatMoney(value) {
        return Number(value || 0).toLocaleString(Qt.locale("fr_MA"), "f", 2) + " MAD";
    }

    function selectedDocument() {
        var documentId = Number(documentPicker.currentValue || 0);
        return eligibleDocuments.find(function(option) {
            return Number(option.value) === documentId;
        }) || null;
    }

    function fillMaximumAllocation() {
        var option = selectedDocument();
        if (!option) {
            allocationAmountField.text = "";
            return;
        }
        var paymentAmount = numberValue(amountField.text);
        var paymentRemaining = Math.max(0, paymentAmount - root.allocatedAmount);
        var maximum = Math.min(Number(option.remaining || 0), paymentRemaining);
        allocationAmountField.text = maximum > 0
                ? maximum.toLocaleString(Qt.locale("fr_FR"), "f", 2) : "";
        errorMessage = maximum > 0 ? "" : qsTr("Le règlement ne contient plus de montant disponible à affecter.");
    }

    function addAllocation() {
        var option = selectedDocument();
        var value = numberValue(allocationAmountField.text);
        if (!option || !isFinite(value) || value <= 0) {
            errorMessage = qsTr("Sélectionnez un document et saisissez un montant valide.");
            return;
        }
        var documentRemaining = numberValue(option.remaining);
        if (exceedsCurrencyBalance(value, documentRemaining)) {
            errorMessage = qsTr("Le montant dépasse le solde restant du document.");
            return;
        }
        if (exceedsCurrencyBalance(value, unallocatedAmount)) {
            errorMessage = qsTr("Le montant dépasse le solde disponible du règlement.");
            return;
        }
        value = boundedAllocation(value, documentRemaining, unallocatedAmount);
        allocations = allocations.concat([{
            id: option.value,
            documentId: option.value,
            documentCode: option.code,
            documentType: option.type,
            date: option.date,
            total: option.total,
            paid: option.paid,
            remaining: option.remaining,
            amount: value
        }]);
        allocationAmountField.text = "";
        documentPicker.currentIndex = -1;
        errorMessage = "";
        refreshDirty();
    }

    function removeAllocations(documentIds) {
        allocations = allocations.filter(function(row) {
            return documentIds.indexOf(row.documentId) < 0;
        });
        allocationGrid.selectedIds = [];
        refreshDirty();
    }

    function savePayment() {
        if (!backend || busy)
            return false;
        dateField.commit();
        if (tierPicker.currentIndex < 0 || !dateField.hasValue || modePicker.currentIndex < 0 || amountField.text === "") {
            errorMessage = qsTr("Renseignez le tiers, la date, le mode et le montant.");
            return false;
        }
        backend.savePayment({
            id: paymentId,
            code: codeField.text,
            automaticCode: editorAction !== "edit" && codeField.text.trim() === generatedCode,
            tierId: tierPicker.currentValue,
            date: Qt.formatDate(dateField.value, "yyyy-MM-dd"),
            mode: modePicker.currentText,
            status: statusPicker.currentText,
            amount: amountField.text,
            reference: referenceField.text,
            description: descriptionField.text,
            allocations: allocations
        });
        return true;
    }
    function requestSave() { return savePayment(); }

    Connections {
        target: root.backend
        function onPaymentLoaded(payment, loadedAllocations) {
            root.loadingFields = true;
            root.paymentId = Number(payment.id || 0);
            root.codeField.text = payment.code || "";
            root.generatedCode = payment.automaticCode ? payment.code || "" : "";
            root.financialFieldsLocked = Boolean(payment.financialLocked);
            root.readOnlyPayment = Boolean(payment.readOnly);
            root.codeField.readOnly = root.financialFieldsLocked || root.readOnlyPayment;
            root.tierPicker.currentIndex = root.indexForValue(root.backend.tiers, payment.tierId);
            root.dateField.value = new Date(payment.date + "T00:00:00");
            root.dateField.hasValue = true;
            root.modePicker.currentIndex = root.indexForText(root.modePicker.model, payment.mode);
            root.statusPicker.currentIndex = root.indexForText(root.statusPicker.model, payment.status);
            root.amountField.text = payment.amount || "";
            root.referenceField.text = payment.reference || "";
            root.descriptionField.text = payment.description || "";
            root.allocations = loadedAllocations;
            Qt.callLater(function() {
                root.loadingFields = false;
                root.captureDraftBaseline();
            });
        }
        function onLoadFailed(code) { root.errorMessage = qsTr("Impossible de charger le règlement."); }
        function onSaveFailed(code) {
            root.errorMessage = code === "overallocated_payment" ? qsTr("Le montant affecté dépasse le montant du règlement.")
                              : code === "invalid_allocation" ? qsTr("Une affectation est invalide ou dépasse le solde du document.")
                              : code === "duplicate_code" ? qsTr("Ce code règlement existe déjà.")
                              : code === "locked_payment" ? qsTr("Les données financières d’un règlement affecté ne peuvent plus être modifiées.")
                              : code === "cancelled_payment" ? qsTr("Un règlement annulé est en lecture seule.")
                              : qsTr("Impossible d’enregistrer le règlement.");
        }
        function onPaymentSaved(id, code) {
            root.generatedCode = code;
            root.codeField.text = code;
            root.captureDraftBaseline();
            root.saved(id, code);
            root.backRequested();
        }
    }
    Connections {
        target: root.codeField
        function onTextChanged() { root.markDirty(); }
        function onTrailingClicked() {
            if (root.backend && !root.financialFieldsLocked && !root.readOnlyPayment)
                root.backend.generateCode(root.dateField.hasValue
                    ? Qt.formatDate(root.dateField.value, "yyyy-MM-dd") : "");
        }
    }
    Connections { target: root.tierPicker; function onActivated(index) { root.markDirty(); } }
    Connections {
        target: root.documentPicker
        function onActivated(index) { root.fillMaximumAllocation(); }
    }
    Connections {
        target: root.allocationGrid
        function onRowActivated(document) {
            root.documentRequested(Number(document.documentId), root.category);
        }
        function onContextMenuRequested(document, x, y) {
            allocationMenu.targetRecord = document;
            allocationMenu.popup(root.allocationGrid, x, y);
        }
    }
    Connections {
        target: root.dateField
        function onDateEdited(value) {
            root.markDirty();
        }
        function onDateCleared() { root.markDirty(); }
    }
    Connections {
        target: root.backend
        function onCodeGenerated(code) {
            root.generatedCode = code;
            root.codeField.text = code;
        }
        function onCodeGenerationFailed(code) {
            root.errorMessage = qsTr("Impossible de générer le code règlement.");
        }
    }
    Connections { target: root.modePicker; function onActivated(index) { root.markDirty(); } }
    Connections { target: root.statusPicker; function onActivated(index) { root.markDirty(); } }
    Connections { target: root.amountField; function onTextChanged() { root.markDirty(); } }
    Connections { target: root.referenceField; function onTextChanged() { root.markDirty(); } }
    Connections { target: root.descriptionField; function onTextChanged() { root.markDirty(); } }
    Connections { target: root.addAllocationButton; function onClicked() { root.addAllocation(); } }
    Connections {
        target: root.removeAllocationButton
        function onClicked() {
            root.removeAllocations(root.allocationGrid.selectedIds);
        }
    }
    Connections { target: root.saveButton; function onClicked() { root.savePayment(); } }
    Connections {
        target: root.backButton
        function onClicked() { root.backRequested(); }
    }
    ContextMenu {
        id: allocationMenu
        ContextMenuItem {
            text: qsTr("Ouvrir le document")
            iconName: "open"
            onTriggered: root.documentRequested(
                Number(allocationMenu.targetRecord.documentId), root.category
            )
        }
        MenuSeparator {}
        ContextMenuItem {
            text: qsTr("Retirer l’affectation")
            iconName: "delete"
            destructive: true
            enabled: !root.paymentReadOnly
            onTriggered: root.removeAllocations([
                Number(allocationMenu.targetRecord.documentId)
            ])
        }
    }
    DirtyFormBinding {
        id: dirtyBinding
        backend: root.backend
        collectDraft: root.dirtyDraft
    }
}
