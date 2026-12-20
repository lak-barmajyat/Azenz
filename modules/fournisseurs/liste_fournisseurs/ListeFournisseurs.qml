import QtQuick
import "../../../qml/components"

ListeFournisseursView {
    id: root
    property var sourceRows: []
    property string backendError: ""
    signal actionRequested(string action, var records)
    records: backend ? backend.records : behavior.filteredRows
    totalCount: backend ? backend.totalCount : records.length
    loadingMore: backend ? backend.busy && records.length > 0 : false
    serverSideSorting: Boolean(backend)

    // qmllint disable unqualified
    readonly property var backend: typeof listeFournisseursModel !== "undefined" ? listeFournisseursModel : null
    // qmllint enable unqualified

    Component.onCompleted: {
        if (backend)
            backend.refresh();
    }

    function resetFilters() { behavior.resetFilters(); }
    function refreshList() { dispatchAction("refresh", []); }
    function dispatchAction(action, records) {
        if (backend && action === "refresh")
            backend.refresh();
        else if (backend && action === "delete")
            backend.deletePartners(records.map(function(record) { return record.id; }));
        else
            actionRequested(action, records);
    }

    EntityListBehavior {
        id: behavior
        view: root
        sourceRows: root.backend ? root.backend.records : root.sourceRows
        backend: root.backend
        onActionRequested: function(action, records) { root.dispatchAction(action, records); }
    }
    Connections {
        target: root.backend
        function onDataChanged() { root.backendError = ""; }
        function onLoadFailed(code) {
            root.backendError = qsTr("Impossible de charger les fournisseurs.");
            backendErrorDialog.open();
        }
        function onDeleteFailed(code) {
            root.backendError = code === "tier_in_use"
                    ? qsTr("Ce fournisseur est utilisé par un document ou un règlement et ne peut pas être supprimé.")
                    : qsTr("Impossible de supprimer le fournisseur.");
            backendErrorDialog.open();
        }
    }
    AzenzDialog {
        id: backendErrorDialog
        dialogType: "error"
        title: qsTr("Erreur")
        message: root.backendError
    }
}
