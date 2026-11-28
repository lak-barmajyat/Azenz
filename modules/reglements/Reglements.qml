import QtQuick
import "../../qml/components"
import "ReglementsSample.js" as Sample

ReglementsView {
    id: root
    objectName: "reglementsScreen"
    property bool previewMode: false
    property var sourceRows: []
    property bool loadError: false
    readonly property string category: activeTab === 1 ? "fournisseurs" : "clients"
    // qmllint disable unqualified
    readonly property var backend: typeof reglementsModel !== "undefined" ? reglementsModel : null
    // qmllint enable unqualified
    readonly property var totals: backend ? backend.totals : ({total: 0, affected: 0, remaining: 0})

    signal actionRequested(string action, var records)
    signal backRequested

    rows: backend ? backend.records : []
    busy: backend ? backend.busy : false
    clientCount: backend ? backend.counts.clients : 0
    supplierCount: backend ? backend.counts.suppliers : 0
    totalText: formatMoney(totals.total)
    affectedText: formatMoney(totals.affected)
    remainingText: formatMoney(totals.remaining)
    footerText: qsTr("%1 règlements %2 affichés")
                .arg(rows.length).arg(activeTab === 1 ? qsTr("fournisseurs") : qsTr("clients"))

    function formatMoney(value) {
        return Number(value).toLocaleString(Qt.locale("fr_MA"), "f", 2) + " MAD";
    }

    function applyFilters() {
        filters.startDate.commit();
        filters.endDate.commit();
        if (filters.startDate.validationState === "error" || filters.endDate.validationState === "error") {
            filterError = qsTr("Veuillez saisir des dates valides (JJ/MM/AAAA).");
            return;
        }
        grid.selectedIds = [];
        if (backend)
            backend.applyFilters(category, filters.codeText, filters.tierCodeText,
                                 filters.tierText, filters.commentText,
                                 filters.modePicker.currentIndex > 0 ? filters.modePicker.currentText : "",
                                 filters.statusPicker.currentIndex > 0 ? filters.statusPicker.currentText : "",
                                 filters.startDate.hasValue ? Qt.formatDate(filters.startDate.value, "yyyy-MM-dd") : "",
                                 filters.endDate.hasValue ? Qt.formatDate(filters.endDate.value, "yyyy-MM-dd") : "");
    }

    function resetFilters() {
        filters.resetFields();
        grid.selectedIds = [];
        applyFilters();
    }

    function selectedRows() {
        return rows.filter(function(row) { return grid.selectedIds.indexOf(row.id) >= 0; });
    }

    Component.onCompleted: {
        if (!backend)
            return;
        applyFilters();
        if (previewMode)
            backend.setPreviewRecords(sourceRows.length ? sourceRows : Sample.rows.slice());
        else
            backend.refresh();
    }
    onSourceRowsChanged: if (previewMode && backend) backend.setPreviewRecords(sourceRows)
    onActiveTabChanged: {
        if (filters) {
            filters.clearQueries();
            grid.selectedIds = [];
            applyFilters();
        }
    }

    Connections {
        target: root.backend
        function onDataChanged() { root.loadError = false; root.filterError = ""; }
        function onLoadFailed(code) {
            root.loadError = true;
            root.filterError = qsTr("Impossible de charger les règlements.");
        }
        function onValidationFailed(code) {
            root.filterError = code === "invalid_range"
                    ? qsTr("La date de début doit précéder la date de fin.")
                    : qsTr("Veuillez saisir des dates valides (JJ/MM/AAAA).");
        }
    }
    Connections { target: root.filters; function onApplyRequested() { root.applyFilters(); } function onResetRequested() { root.resetFilters(); } }
    Connections { target: root.newButton; function onClicked() { root.actionRequested("new", []); } }
    Connections { target: root.editButton; function onClicked() { root.actionRequested("edit", root.selectedRows()); } }
    Connections { target: root.deleteButton; function onClicked() { root.actionRequested("delete", root.selectedRows()); } }
    Connections { target: root.duplicateButton; function onClicked() { root.actionRequested("duplicate", root.selectedRows()); } }
    Connections { target: root.printButton; function onClicked() { root.actionRequested("print", root.selectedRows()); } }
    Connections { target: root.exportButton; function onClicked() { root.actionRequested("export", root.rows); } }
    Connections { target: root.refreshButton; function onClicked() { if (root.backend) root.backend.refresh(); } }
    Connections { target: root.backButton; function onClicked() { root.backRequested(); } }
    Connections {
        target: root.grid
        function onRowActivated(record) { root.actionRequested("edit", [record]); }
        function onContextMenuRequested(record, x, y) {
            rowMenu.targetRecord = record;
            rowMenu.popup(root.grid, x, y);
        }
    }
    ContextMenu {
        id: rowMenu
        ContextMenuItem { text: qsTr("Modifier"); iconName: "edit"; onTriggered: root.actionRequested("edit", [rowMenu.targetRecord]) }
        ContextMenuItem { text: qsTr("Dupliquer"); iconName: "copy"; onTriggered: root.actionRequested("duplicate", [rowMenu.targetRecord]) }
        ContextMenuItem { text: qsTr("Supprimer"); iconName: "delete"; destructive: true; onTriggered: root.actionRequested("delete", [rowMenu.targetRecord]) }
    }
}
