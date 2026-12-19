import QtQuick
import "../../../qml/components"

ListeFamillesView {
    id: root
    property var sourceRows: []
    signal actionRequested(string action, var records)
    records: behavior.filteredRows

    function resetFilters() { behavior.resetFilters(); }

    EntityListBehavior {
        id: behavior
        view: root
        sourceRows: root.sourceRows
        onActionRequested: function(action, records) { root.actionRequested(action, records); }
    }
}
