import QtQuick
import "../../../qml/components"

ListeFamillesView {
    id: root
    property var sourceRows: []
    property string backendError: ""
    signal actionRequested(string action, var records)
    records: backend ? backend.records : behavior.filteredRows
    totalCount: backend ? backend.totalCount : records.length
    loadingMore: backend ? backend.busy && records.length > 0 : false
    serverSideSorting: Boolean(backend)

    // qmllint disable unqualified
    readonly property var backend: typeof listeFamillesModel !== "undefined" ? listeFamillesModel : null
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
            backend.deleteFamilies(records.map(function(record) { return record.id; }));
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
            root.backendError = qsTr("Impossible de charger les familles.");
            backendErrorDialog.open();
        }
        function onDeleteFailed(code) {
            root.backendError = code === "family_in_use"
                    ? qsTr("Cette famille contient des articles et ne peut pas être supprimée.")
                    : qsTr("Impossible de supprimer la famille.");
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
