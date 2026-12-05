import QtQuick
import "../../../qml/components"

NouveauDocumentView {
    id: root
    property var sourceRows: []
    property var articles: []
    property bool previewMode: false
    property int nextId: 1
    property string documentMode: "new"
    property int editingDocumentId: 0
    property int sourceDocumentId: 0
    property bool documentReady: false
    property bool baselinePending: false
    property string savedDraftState: ""
    property string requestedSearchField: ""
    property string requestedSearchQuery: ""
    property bool draftResolved: false
    // qmllint disable unqualified
    readonly property var backend: typeof nouveauDocumentModel !== "undefined" ? nouveauDocumentModel : null
    // qmllint enable unqualified
    signal backRequested
    signal saved
    signal documentRequested(string action, var document)
    signal articleSearchRequested(string key, string query)

    rows: sourceRows
    busy: backend ? backend.busy : false
    searchBusy: backend ? backend.busy : false
    documentTypes: backend ? backend.documentTypes : [
        {text: qsTr("Entrée de stock"), value: "ENTREE", movementType: "ENTREE"},
        {text: qsTr("Sortie de stock"), value: "SORTIE", movementType: "SORTIE"},
        {text: qsTr("Ajustement"), value: "AJUSTEMENT", movementType: "AJUSTEMENT"},
        {text: qsTr("Inventaire"), value: "INVENTAIRE", movementType: "INVENTAIRE"}
    ]
    onSourceRowsChanged: {
        rows = sourceRows;
        nextId = sourceRows.reduce(function (maximum, row) {
            return Math.max(maximum, Number(row.id) || 0);
        }, 0) + 1;
    }
    canAddLine: validLine(grid.draft)
    canUpdateLine: validLine(grid.editDraft)

    function draft() {
        return {
            code: codeField.text,
            type: typeField.currentValue || "",
            date: dateField.hasValue ? Qt.formatDate(dateField.value, "yyyy-MM-dd") : "",
            status: qsTr("Brouillon"),
            comment: commentField.text,
            lines: rows.slice()
        };
    }
    function draftState() {
        return JSON.stringify(draft());
    }
    function captureBaseline() {
        savedDraftState = draftState();
        baselinePending = false;
    }
    function hasUnsavedChanges() {
        if (draftResolved)
            return false;
        if (documentMode === "duplicate")
            return true;
        if (savedDraftState === "")
            return rows.length > 0 || commentField.text.trim() !== "";
        return draftState() !== savedDraftState;
    }
    function discardUnsavedChanges() {
        draftResolved = true;
    }
    function requestBack() {
        if (hasUnsavedChanges()) {
            pendingLeaveAction = "back";
            discardChanges.open();
        } else {
            backRequested();
        }
    }
    function requestNew() {
        if (hasUnsavedChanges()) {
            pendingLeaveAction = "new";
            discardChanges.open();
        } else {
            openDocument("new", 0);
            if (!backend)
                documentRequested("new", draft());
        }
    }
    function selectedMovementType() {
        var selectedType = typeField.currentIndex >= 0
                ? documentTypes[typeField.currentIndex] : null;
        return selectedType ? selectedType.movementType : "";
    }
    function validLine(values) {
        var quantity = Number(String(values.quantity ?? "").replace(",", "."));
        var finalCount = ["AJUSTEMENT", "INVENTAIRE"].indexOf(selectedMovementType()) >= 0;
        return Number(values.articleId || 0) > 0
                && String(values.reference || "").trim() !== ""
                && String(values.description || "").trim() !== ""
                && isFinite(quantity) && quantity >= 0 && (finalCount || quantity > 0);
    }
    function clearLine() {
        grid.clearDraft();
        grid.finishEdit();
        grid.selectedIds = [];
        formError = "";
    }
    function saveLine(values, record, suggestion) {
        var merged = Object.assign({}, record || {}, values || {}, suggestion || {});
        if (!validLine(merged)) {
            var finalCount = ["AJUSTEMENT", "INVENTAIRE"].indexOf(selectedMovementType()) >= 0;
            formError = finalCount
                    ? qsTr("Sélectionnez un article et saisissez une quantité nulle ou positive.")
                    : qsTr("Sélectionnez un article et saisissez une quantité positive.");
            return;
        }
        var value = Number(String(merged.quantity).replace(",", "."));
        var result = rows.slice();
        var line = {
            id: record ? record.id : nextId++,
            lineId: record ? record.lineId || null : null,
            articleId: Number(merged.articleId),
            reference: String(merged.reference).trim(),
            description: String(merged.description).trim(),
            quantity: value.toFixed(2).replace(".", ","),
            comment: String(merged.comment || "").trim()
        };
        var index = record ? result.findIndex(function (row) { return row.id === record.id; }) : -1;
        if (index >= 0)
            result[index] = line;
        else
            result.push(line);
        rows = result;
        formError = "";
        if (record)
            grid.finishEdit();
    }
    function duplicateLine(record) {
        saveLine(record, null, record);
    }
    function removeLine(record) {
        rows = rows.filter(function (row) { return row.id !== record.id; });
        if (grid.editingRowId === record.id)
            grid.finishEdit();
    }
    function searchArticles(key, query) {
        requestedSearchField = key;
        requestedSearchQuery = query;
        if (previewMode) {
            var needle = query.toLowerCase();
            var matches = articles.filter(function (article) {
                return String(article[key] || "").toLowerCase().indexOf(needle) >= 0;
            }).slice(0, 8);
            articleSearchResults = {field: key, query: query, items: matches};
        } else if (backend) {
            backend.searchArticles(key, query);
        } else {
            articleSearchRequested(key, query);
        }
    }
    function openDocument(action, documentId) {
        draftResolved = false;
        documentMode = action === "duplicate" ? "duplicate" : action === "edit" ? "edit" : "new";
        sourceDocumentId = documentId || 0;
        documentReady = false;
        baselinePending = true;
        savedDraftState = "";
        editingDocumentId = documentMode === "edit" ? documentId : 0;
        codeField.text = "";
        typeField.currentIndex = -1;
        commentField.text = "";
        rows = [];
        nextId = 1;
        articleSearchResults = {field: "", query: "", items: []};
        clearLine();
        if (backend)
            backend.loadLookups();
    }
    function typeIndex(code) {
        for (var index = 0; index < documentTypes.length; ++index)
            if (documentTypes[index].value === code)
                return index;
        return -1;
    }

    Component.onCompleted: Qt.callLater(function () {
        if (documentMode === "new")
            root.openDocument("new", 0);
    })
    Connections {
        target: root.grid
        function onSearchRequested(key, query) { root.searchArticles(key, query); }
        function onAddRequested(values, suggestion) { root.saveLine(values, null, suggestion); }
        function onUpdateRequested(record, values, suggestion) {
            root.saveLine(values, record, suggestion);
        }
        function onRemoveRequested(record) { root.removeLine(record); }
        function onContextMenuRequested(record, x, y) {
            lineMenu.targetRecord = record;
            lineMenu.popup(root.grid, x, y);
        }
    }
    Connections {
        target: root.saveButton
        function onClicked() {
            if (root.backend && !root.previewMode)
                root.backend.saveDocument(root.draft(), root.editingDocumentId);
            else
                root.documentRequested("validate", root.draft());
        }
    }
    Connections { target: root.backButton; function onClicked() { root.requestBack(); } }
    Connections { target: root.newButton; function onClicked() { root.requestNew(); } }
    Connections {
        target: root.backend
        function onLookupsChanged() {
            if (root.sourceDocumentId === 0 && root.typeField.currentIndex < 0
                    && root.documentTypes.length > 0)
                root.typeField.currentIndex = 0;
            if (root.documentTypes.length === 0)
                root.formError = qsTr("Aucun type de document de stock actif n’est configuré.");
            if (root.sourceDocumentId > 0)
                root.backend.loadDocument(root.sourceDocumentId, root.documentMode === "duplicate");
        }
        function onArticleSearchChanged() {
            root.articleSearchResults = {
                field: root.requestedSearchField,
                query: root.requestedSearchQuery,
                items: root.backend.articleSearchResults
            };
        }
        function onDocumentLoaded(document) {
            root.editingDocumentId = root.documentMode === "edit" ? document.id : 0;
            root.commentField.text = document.comment;
            root.typeField.currentIndex = root.typeIndex(document.type);
            root.dateField.value = new Date(document.date + "T00:00:00");
            root.dateField.hasValue = true;
            root.sourceRows = document.lines;
            root.documentReady = true;
            if (root.documentMode === "duplicate")
                root.backend.generateDocumentCode(root.typeField.currentValue || "");
            else {
                root.codeField.text = document.code;
                Qt.callLater(root.captureBaseline);
            }
        }
        function onDocumentCodeChanged() {
            root.codeField.text = root.backend.documentCode;
            if (root.baselinePending && root.documentMode === "new" && root.backend.documentCode)
                Qt.callLater(root.captureBaseline);
        }
        function onCodeGenerationFailed() {
            root.formError = qsTr("Impossible de générer le prochain code document.");
        }
        function onDocumentSaved(documentId, code) {
            root.editingDocumentId = documentId;
            root.codeField.text = code;
            root.captureBaseline();
            root.draftResolved = true;
            root.saved();
            root.backRequested();
        }
        function onValidationFailed(code) {
            root.formError = code === "negative_stock"
                    ? qsTr("Cette opération rendrait le stock négatif.")
                    : qsTr("Vérifiez le type, la date et les lignes du document.");
        }
        function onLoadFailed(code) {
            root.formError = code === "invalid_document"
                    ? qsTr("Ce document n’existe plus.")
                    : qsTr("Impossible de charger les données du document.");
        }
        function onSaveFailed(code) {
            root.formError = code === "negative_stock"
                    ? qsTr("Cette opération rendrait le stock négatif.")
                    : code === "duplicate_code" ? qsTr("Ce code document existe déjà.")
                    : qsTr("Impossible d’enregistrer le document.");
        }
    }
    Connections {
        target: root.typeField
        function onCurrentValueChanged() {
            if (root.backend && root.documentMode !== "edit"
                    && (root.sourceDocumentId === 0 || root.documentReady))
                root.backend.generateDocumentCode(root.typeField.currentValue || "");
        }
    }
    property string pendingLeaveAction: ""
    ContextMenu {
        id: lineMenu
        ContextMenuItem {
            text: qsTr("Modifier")
            iconName: "edit"
            onTriggered: root.grid.beginEdit(lineMenu.targetRecord)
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
    AzenzDialog {
        id: discardChanges
        objectName: "stockDocumentDiscardChanges"
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Voulez-vous quitter sans enregistrer vos modifications ?")
        confirmText: qsTr("Quitter sans enregistrer")
        onAccepted: {
            root.draftResolved = true;
            if (root.pendingLeaveAction === "new") {
                root.openDocument("new", 0);
                if (!root.backend)
                    root.documentRequested("new", root.draft());
            } else {
                root.backRequested();
            }
            root.pendingLeaveAction = "";
        }
        onRejected: root.pendingLeaveAction = ""
    }
}
