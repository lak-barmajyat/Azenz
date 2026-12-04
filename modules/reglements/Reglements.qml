import QtQuick
import QtQuick.Dialogs
import "../../qml/components"
import "ReglementsSample.js" as Sample

ReglementsView {
    id: root
    objectName: "reglementsScreen"
    property bool previewMode: false
    property var sourceRows: []
    property bool loadError: false
    property var pendingCancellation: []
    readonly property string category: activeTab === 1 ? "fournisseurs" : "clients"
    // qmllint disable unqualified
    readonly property var backend: typeof reglementsModel !== "undefined" ? reglementsModel : null
    // qmllint enable unqualified
    readonly property var totals: backend ? backend.totals : ({total: 0, affected: 0, remaining: 0, cancelled: 0})

    signal actionRequested(string action, var records)
    signal backRequested

    rows: backend ? backend.records : []
    busy: backend ? backend.busy : false
    clientCount: backend ? backend.counts.clients : 0
    supplierCount: backend ? backend.counts.suppliers : 0
    totalText: formatMoney(totals.total)
    affectedText: formatMoney(totals.affected)
    remainingText: formatMoney(totals.remaining)
    cancelledText: formatMoney(totals.cancelled)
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

    function requestAction(action, target) {
        if (busy)
            return;
        var selected = target || selectedRows();
        if (["edit", "duplicate"].indexOf(action) >= 0 && selected.length !== 1)
            return;
        if (["delete", "print"].indexOf(action) >= 0 && selected.length === 0)
            return;
        if (action === "delete" && !previewMode) {
            pendingCancellation = selected.slice();
            confirmCancellation.open();
            return;
        }
        if (action === "export" && !previewMode) {
            exportDialog.open();
            return;
        }
        if (action === "print" && !previewMode && backend) {
            backend.printPayments(selected.map(function(row) { return row.id; }));
            return;
        }
        actionRequested(action, selected);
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
        function onCancellationCompleted(count) { root.filterError = ""; }
        function onCancellationFailed(code) {
            root.filterError = code === "already_cancelled"
                    ? qsTr("Un règlement sélectionné est déjà annulé.")
                    : code === "invalid_balance"
                    ? qsTr("Annulation impossible : les soldes des documents sont incohérents.")
                    : qsTr("Impossible d’annuler les règlements sélectionnés.");
        }
        function onExportCompleted(path) { root.filterError = ""; }
        function onExportFailed(code) { root.filterError = qsTr("Impossible d’enregistrer le fichier d’export."); }
        function onPrintCompleted(path) { root.filterError = ""; }
        function onPrintFailed(code) {
            root.filterError = code === "open_failed"
                    ? qsTr("Le PDF a été créé, mais son ouverture a échoué.")
                    : qsTr("Impossible de créer le règlement à imprimer.");
        }
    }
    Connections { target: root.filters; function onApplyRequested() { root.applyFilters(); } function onResetRequested() { root.resetFilters(); } }
    Connections { target: root.newButton; function onClicked() { root.requestAction("new", []); } }
    Connections { target: root.editButton; function onClicked() { root.requestAction("edit"); } }
    Connections { target: root.deleteButton; function onClicked() { root.requestAction("delete"); } }
    Connections { target: root.duplicateButton; function onClicked() { root.requestAction("duplicate"); } }
    Connections { target: root.printButton; function onClicked() { root.requestAction("print"); } }
    Connections { target: root.exportButton; function onClicked() { root.requestAction("export", root.rows); } }
    Connections { target: root.refreshButton; function onClicked() { if (root.backend) root.backend.refresh(); } }
    Connections { target: root.backButton; function onClicked() { root.backRequested(); } }
    Connections {
        target: root.grid
        function onRowActivated(record) { root.requestAction("edit", [record]); }
        function onContextMenuRequested(record, x, y) {
            rowMenu.targetRecord = record;
            rowMenu.popup(root.grid, x, y);
        }
    }
    ContextMenu {
        id: rowMenu
        ContextMenuItem { text: qsTr("Modifier"); iconName: "edit"; onTriggered: root.requestAction("edit", [rowMenu.targetRecord]) }
        ContextMenuItem { text: qsTr("Dupliquer"); iconName: "copy"; onTriggered: root.requestAction("duplicate", [rowMenu.targetRecord]) }
        ContextMenuItem { text: qsTr("Imprimer"); iconName: "print"; onTriggered: root.requestAction("print", [rowMenu.targetRecord]) }
        MenuSeparator {}
        ContextMenuItem { text: qsTr("Annuler"); iconName: "delete"; destructive: true; onTriggered: root.requestAction("delete", [rowMenu.targetRecord]) }
    }
    AzenzDialog {
        id: confirmCancellation
        dialogType: "destructive"
        title: qsTr("Confirmer l’annulation")
        message: qsTr("Annuler %n règlement(s) sélectionné(s) ?", "", root.pendingCancellation.length)
        supportingMessage: qsTr("Les affectations seront retirées et les soldes des documents recalculés.")
        onAccepted: {
            if (root.backend)
                root.backend.cancelPayments(root.pendingCancellation.map(function(row) { return row.id; }));
            root.pendingCancellation = [];
        }
        onRejected: root.pendingCancellation = []
    }
    FileDialog {
        id: exportDialog
        title: qsTr("Exporter la liste des règlements")
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("Fichier Excel CSV (*.csv)")]
        defaultSuffix: "csv"
        onAccepted: if (root.backend) root.backend.exportCsv(selectedFile, root.rows)
    }
}
