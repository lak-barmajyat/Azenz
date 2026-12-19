import QtQuick
import "../../../qml/components"

NouveauFournisseurView {
    id: root
    signal backRequested
    signal saveRequested(var record)
    signal saved
    Component.onCompleted: behavior.openRecord("new", {})

    function openRecord(action, record) { behavior.openRecord(action, record); }
    function hasUnsavedChanges() { return behavior.hasUnsavedChanges(); }
    function discardUnsavedChanges() { behavior.discardUnsavedChanges(); }
    function markSaved() { behavior.markSaved(); }

    PartnerEditorBehavior {
        id: behavior
        view: root
        onBackRequested: root.backRequested()
        onSaveRequested: function(record) { root.saveRequested(record); }
        onSaved: root.saved()
    }
}
