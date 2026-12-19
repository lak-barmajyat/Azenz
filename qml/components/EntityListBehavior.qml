import QtQuick

Item {
    id: root
    anchors.fill: parent
    property var view: null
    property var sourceRows: []
    property var backend: null
    property string codeRole: "code"
    property string nameRole: "name"
    property string typeRole: "type"
    property var appliedFilters: ({code: "", name: "", type: ""})
    property var pendingDelete: []
    readonly property var filteredRows: sourceRows.filter(function(row) {
        var filters = root.appliedFilters;
        return String(row[root.codeRole] || "").toLowerCase().indexOf(filters.code) >= 0
            && String(row[root.nameRole] || "").toLowerCase().indexOf(filters.name) >= 0
            && (!filters.type || String(row[root.typeRole] || "") === filters.type);
    })
    readonly property var selectedRecords: view ? view.records.filter(function(row) {
        return view.grid.selectedIds.indexOf(row.id) >= 0;
    }) : []
    signal actionRequested(string action, var records)

    function applyFilters() {
        appliedFilters = {
            code: view.codeFilter.text.trim().toLowerCase(),
            name: view.nameFilter.text.trim().toLowerCase(),
            type: view.showTypeFilter ? String(view.typeFilter.currentValue || "") : ""
        };
        if (backend) {
            if (view.showTypeFilter)
                backend.applyFilters(view.codeFilter.text, view.nameFilter.text,
                                     String(view.typeFilter.currentValue || ""));
            else
                backend.applyFilters(view.codeFilter.text, view.nameFilter.text);
        }
    }
    function resetFilters() {
        view.codeFilter.text = "";
        view.nameFilter.text = "";
        view.typeFilter.currentIndex = 0;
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

    Connections {
        target: root.view ? root.view.newButton : null
        function onClicked() { root.requestAction("new"); }
    }
    Connections {
        target: root.view ? root.view.editButton : null
        function onClicked() { root.requestAction("edit"); }
    }
    Connections {
        target: root.view ? root.view.deleteButton : null
        function onClicked() { root.requestAction("delete"); }
    }
    Connections {
        target: root.view ? root.view.refreshButton : null
        function onClicked() { root.actionRequested("refresh", []); }
    }
    Connections {
        target: root.view ? root.view.actions : null
        function onApplyRequested() { root.applyFilters(); }
        function onResetRequested() { root.resetFilters(); }
    }
    Connections {
        target: root.view ? root.view.grid : null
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
            rowMenu.popup(root.view.grid, x, y);
        }
        function onRowActivated(record) { root.actionRequested("edit", [record]); }
    }
    Shortcut {
        sequence: "Ctrl+N"
        enabled: root.view && root.view.visible
        onActivated: root.requestAction("new")
    }
    ContextMenu {
        id: rowMenu
        ContextMenuItem {
            text: qsTr("Ouvrir")
            iconName: "open"
            enabled: Boolean(rowMenu.targetRecord && rowMenu.targetRecord.enabled !== false)
            onTriggered: root.requestAction("edit", [rowMenu.targetRecord])
        }
        ContextMenuItem {
            text: qsTr("Modifier")
            iconName: "edit"
            enabled: Boolean(rowMenu.targetRecord && rowMenu.targetRecord.enabled !== false)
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
            enabled: Boolean(rowMenu.targetRecord && rowMenu.targetRecord.enabled !== false)
            onTriggered: root.requestAction("delete", [rowMenu.targetRecord])
        }
        MenuSeparator {}
        ContextMenuItem {
            text: qsTr("Actualiser")
            iconName: "refresh"
            onTriggered: root.actionRequested("refresh", [])
        }
    }
    AzenzDialog {
        id: confirmDelete
        dialogType: "destructive"
        title: qsTr("Confirmer la suppression")
        message: qsTr("Supprimer %n élément(s) sélectionné(s) ?", "", root.pendingDelete.length)
        onAccepted: {
            root.actionRequested("delete", root.pendingDelete);
            root.pendingDelete = [];
        }
        onRejected: root.pendingDelete = []
    }
}
