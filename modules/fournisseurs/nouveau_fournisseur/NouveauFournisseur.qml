import QtQuick
import "../../../qml/components"

NouveauFournisseurView {
    id: root
    signal backRequested
    signal saveRequested(var record)
    signal saved
    // qmllint disable unqualified
    readonly property var backend: typeof nouveauFournisseurModel !== "undefined" ? nouveauFournisseurModel : null
    // qmllint enable unqualified
    busy: backend ? backend.busy : false
    canSave: backend ? backend.dirty : false
    Component.onCompleted: root.openRecord("new", {})

    function openRecord(action, record) {
        behavior.openRecord(action, record);
        codeField.readOnly = action === "new" && Boolean(backend);
        if (action === "new" && backend)
            backend.generateCode();
    }
    function hasUnsavedChanges() { return behavior.hasUnsavedChanges(); }
    function discardUnsavedChanges() { behavior.discardUnsavedChanges(); }
    function markSaved() { behavior.markSaved(); }
    function requestSave() { return behavior.requestSave(); }

    PartnerEditorBehavior {
        id: behavior
        view: root
        onBackRequested: root.backRequested()
        onSaveRequested: function(record) {
            if (root.backend)
                root.backend.savePartner(record);
            else
                root.saveRequested(record);
        }
        onSaved: root.saved()
    }
    Connections {
        target: root.backend
        function onValidationFailed(code) {
            root.formError = qsTr("Le code et la raison sociale sont obligatoires.");
        }
        function onSaveFailed(code) {
            root.formError = code === "duplicate_code"
                    ? qsTr("Ce code fournisseur existe déjà.")
                    : code === "not_found"
                    ? qsTr("Ce fournisseur n'existe plus.")
                    : qsTr("Impossible d'enregistrer le fournisseur.");
        }
        function onCodeGenerated(code) {
            if (behavior.mode !== "new")
                return;
            root.formError = "";
            behavior.applyGeneratedCode(code);
        }
        function onCodeGenerationFailed(code) {
            if (behavior.mode === "new")
                root.formError = qsTr("Impossible de générer le code fournisseur.");
        }
        function onPartnerSaved(partnerId, code) {
            root.formError = "";
            behavior.applyGeneratedCode(code);
            behavior.markSaved();
        }
    }
}
