import QtQuick
import "../../../qml/components"

NouvelleFamilleView {
    id: root
    property string mode: "new"
    property var recordId: null
    property string generatedCode: ""
    signal backRequested
    signal saveRequested(var record)
    signal saved
    // qmllint disable unqualified
    readonly property var backend: typeof nouvelleFamilleModel !== "undefined" ? nouvelleFamilleModel : null
    // qmllint enable unqualified
    busy: backend ? backend.busy : false
    canSave: backend ? backend.dirty : false
    Component.onCompleted: openRecord("new", {})

    function collect() {
        return {
            code: codeField.text.trim(),
            automaticCode: mode === "new" && codeField.text.trim() === generatedCode,
            name: nameField.text.trim(),
            description: descriptionField.text.trim(),
            type: String(typeField.currentValue || "Marchandise"),
            vat: Number(vatField.currentValue || 0),
            stockTracked: stockCheck.checked
        };
    }
    function hasUnsavedChanges() {
        return backend ? backend.dirty : false;
    }
    function openRecord(action, record) {
        var value = record || {};
        mode = action;
        recordId = value.id === undefined ? null : value.id;
        codeField.text = value.code || "";
        generatedCode = "";
        nameField.text = value.name || "";
        descriptionField.text = value.description || "";
        var typeValues = ["Marchandise", "Service", "Numérique", "Matière première"];
        var typeIndex = typeValues.indexOf(String(value.type || "Marchandise"));
        typeField.currentIndex = typeIndex >= 0 ? typeIndex : 0;
        var vatValues = [0, 7, 10, 14, 20];
        var index = vatValues.indexOf(Number(value.vat));
        vatField.currentIndex = index >= 0 ? index : 4;
        stockCheck.checked = value.stockTracked === undefined ? true : Boolean(value.stockTracked);
        formError = "";
        dirtyBinding.captureBaseline();
        if (action === "new" && backend)
            backend.generateCode();
    }
    function requestBack() {
        backRequested();
    }
    function requestSave() {
        if (busy)
            return false;
        var record = collect();
        if (!record.code || !record.name) {
            formError = qsTr("Le code et le nom de famille sont obligatoires.");
            return false;
        }
        formError = "";
        record.id = recordId;
        record.mode = mode;
        if (backend)
            backend.saveFamily(record);
        else
            saveRequested(record);
        return true;
    }
    function markSaved() {
        dirtyBinding.captureBaseline();
        saved();
    }
    function applyGeneratedCode(code) {
        generatedCode = code;
        codeField.text = code;
        if (mode === "new")
            dirtyBinding.updateBaselineField("code", code);
    }
    function discardUnsavedChanges() {
        if (backend)
            dirtyBinding.discardChanges();
    }

    Connections {
        target: root.codeField
        function onTrailingClicked() {
            if (root.backend)
                root.backend.generateCode();
        }
    }
    Connections {
        target: root.backend
        function onValidationFailed(code) {
            root.formError = qsTr("Vérifiez les informations saisies.");
        }
        function onCodeGenerated(code) {
            root.formError = "";
            root.applyGeneratedCode(code);
        }
        function onCodeGenerationFailed(code) {
            root.formError = qsTr("Impossible de générer le code famille.");
        }
        function onSaveFailed(code) {
            root.formError = code === "duplicate_code"
                    ? qsTr("Ce code famille existe déjà.")
                    : code === "invalid_vat"
                    ? qsTr("Le taux de TVA sélectionné n'existe plus.")
                    : code === "not_found"
                    ? qsTr("Cette famille n'existe plus.")
                    : qsTr("Impossible d'enregistrer la famille.");
        }
        function onFamilySaved(familyId, code) {
            root.formError = "";
            root.applyGeneratedCode(code);
            root.recordId = familyId;
            root.markSaved();
        }
    }
    Connections {
        target: root.backButton
        function onClicked() { root.requestBack(); }
    }
    Connections {
        target: root.saveButton
        function onClicked() { root.requestSave(); }
    }
    DirtyFormBinding {
        id: dirtyBinding
        backend: root.backend
        collectDraft: root.collect
    }
}
