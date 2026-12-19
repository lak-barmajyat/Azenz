import QtQuick

Item {
    id: root
    anchors.fill: parent
    property var view: null
    property var sourceRows: []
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
    }
    function resetFilters() {
        view.codeFilter.text = "";
        view.nameFilter.text = "";
        view.typeFilter.currentIndex = 0;
        applyFilters();
    }
    function requestAction(action) {
        if (action !== "new" && selectedRecords.length === 0)
            return;
        if (action === "delete") {
            pendingDelete = selectedRecords.slice();
            confirmDelete.open();
        } else {
            actionRequested(action, action === "new" ? [] : selectedRecords);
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
        function onRowActivated(record) { root.actionRequested("edit", [record]); }
    }
    Shortcut {
        sequence: "Ctrl+N"
        enabled: root.view && root.view.visible
        onActivated: root.requestAction("new")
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
