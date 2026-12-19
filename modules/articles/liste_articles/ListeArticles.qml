import QtQuick
import "../../../qml/components"

ListeArticlesView {
    id: root
    property var sourceRows: []
    property var sourceFamilies: []
    property string backendError: ""
    property var appliedFilters: ({code: "", designation: "", family: ""})
    property var pendingDelete: []
    signal actionRequested(string action, var records)

    // qmllint disable unqualified
    readonly property var backend: typeof listeArticlesModel !== "undefined" ? listeArticlesModel : null
    // qmllint enable unqualified

    readonly property var selectedRecords: records.filter(function(row) {
        return grid.selectedIds.indexOf(row.id) >= 0;
    })
    readonly property var availableFamilies: backend ? backend.families : sourceFamilies
    families: [{text: qsTr("Toutes les familles"), value: ""}].concat(availableFamilies.map(function(family) {
        return {text: String(family.name || ""), value: String(family.name || "")};
    }))
    records: backend ? backend.records : sourceRows.filter(function(row) {
        var filters = root.appliedFilters;
        return String(row.code || "").toLowerCase().indexOf(filters.code) >= 0
            && String(row.designation || "").toLowerCase().indexOf(filters.designation) >= 0
            && (!filters.family || String(row.family || "") === filters.family);
    })
    totalCount: backend ? backend.totalCount : records.length
    loadingMore: backend ? backend.busy && records.length > 0 : false
    serverSideSorting: Boolean(backend)
    columns: [
        {key: "code", title: qsTr("CODE ARTICLE"), type: "code"},
        {key: "designation", title: qsTr("DÉSIGNATION"), width: 350, fill: true, wrap: true},
        {key: "stock", title: qsTr("STOCK RÉEL"), type: "int", alignment: "right"},
        {key: "family", title: qsTr("FAMILLE")},
        {key: "purchaseTtc", title: qsTr("PA TTC"), type: "currency", suffix: qsTr("MAD"), alignment: "right"},
        {key: "saleHt", title: qsTr("PV HT"), type: "currency", suffix: qsTr("MAD"), alignment: "right"},
        {key: "vat", title: qsTr("TVA"), type: "dec", suffix: "%", alignment: "right"},
        {key: "saleTtc", title: qsTr("PV TTC"), type: "currency", suffix: qsTr("MAD"), alignment: "right"}
    ]

    Component.onCompleted: {
        if (backend)
            backend.refresh();
    }

    Connections {
        target: root.backend
        function onDataChanged() { root.backendError = ""; }
        function onLoadFailed(code) {
            root.backendError = qsTr("Impossible de charger les articles.");
            backendErrorDialog.open();
        }
        function onDeleteFailed(code) {
            root.backendError = code === "article_in_use"
                    ? qsTr("Cet article est déjà utilisé et ne peut pas être supprimé.")
                    : qsTr("Impossible de supprimer l'article.");
            backendErrorDialog.open();
        }
    }

    function applyFilters() {
        appliedFilters = {
            code: codeFilter.text.trim().toLowerCase(),
            designation: designationFilter.text.trim().toLowerCase(),
            family: familyFilter.currentValue || ""
        };
        if (backend)
            backend.applyFilters(codeFilter.text, designationFilter.text,
                                 familyFilter.currentValue || "");
    }
    function resetFilters() {
        codeFilter.text = "";
        designationFilter.text = "";
        familyFilter.currentIndex = 0;
        applyFilters();
    }
    function requestAction(action, records) {
        var targets = records === undefined ? selectedRecords : records;
        if (action !== "new" && targets.length === 0)
            return;
        if (action === "delete") {
            pendingDelete = targets.slice();
            confirmDelete.open();
        } else {
            actionRequested(action, action === "new" ? [] : targets);
        }
    }

    function refreshList() {
        if (backend)
            backend.refresh();
        else
            actionRequested("refresh", []);
    }

    Connections {
        target: root.newButton
        function onClicked() { root.requestAction("new"); }
    }
    Connections {
        target: root.editButton
        function onClicked() { root.requestAction("edit"); }
    }
    Connections {
        target: root.deleteButton
        function onClicked() { root.requestAction("delete"); }
    }
    Connections {
        target: root.refreshButton
        function onClicked() { root.refreshList(); }
    }
    Connections {
        target: root.applyButton
        function onClicked() { root.applyFilters(); }
    }
    Connections {
        target: root.resetButton
        function onClicked() { root.resetFilters(); }
    }
    Connections {
        target: root.grid
        function onLoadMoreRequested() {
            if (root.backend)
                root.backend.loadMore();
        }
        function onSortRequested(key, direction) {
            if (root.backend)
                root.backend.setSort(key, direction);
        }
        function onContextMenuRequested(record, x, y) {
            rowMenu.targetRecord = record;
            rowMenu.popup(root.grid, x, y);
        }
        function onRowActivated(record) { root.actionRequested("edit", [record]); }
    }
    Shortcut {
        sequence: "Ctrl+N"
        enabled: root.visible
        onActivated: root.requestAction("new")
    }
    ContextMenu {
        id: rowMenu
        ContextMenuItem {
            text: qsTr("Ouvrir")
            iconName: "open"
            onTriggered: root.requestAction("edit", [rowMenu.targetRecord])
        }
        ContextMenuItem {
            text: qsTr("Modifier")
            iconName: "edit"
            onTriggered: root.requestAction("edit", [rowMenu.targetRecord])
        }
        MenuSeparator {}
        ContextMenuItem {
            text: qsTr("Nouveau")
            iconName: "add"
            shortcutText: qsTr("Ctrl+N")
            onTriggered: root.requestAction("new", [])
        }
        ContextMenuItem {
            text: qsTr("Supprimer")
            iconName: "delete"
            destructive: true
            onTriggered: root.requestAction("delete", [rowMenu.targetRecord])
        }
        MenuSeparator {}
        ContextMenuItem {
            text: qsTr("Actualiser")
            iconName: "refresh"
            onTriggered: root.refreshList()
        }
    }
    AzenzDialog {
        id: confirmDelete
        dialogType: "destructive"
        title: qsTr("Confirmer la suppression")
        message: qsTr("Supprimer %n article(s) sélectionné(s) ?", "", root.pendingDelete.length)
        onAccepted: {
            if (root.backend) {
                root.backend.deleteArticles(root.pendingDelete.map(function(record) {
                    return record.id;
                }));
            } else {
                root.actionRequested("delete", root.pendingDelete);
            }
            root.pendingDelete = [];
        }
        onRejected: root.pendingDelete = []
    }
    AzenzDialog {
        id: backendErrorDialog
        dialogType: "error"
        title: qsTr("Erreur")
        message: root.backendError
    }
}
