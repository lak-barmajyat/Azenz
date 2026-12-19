import QtQuick
import "../../../qml/components"

NouvelleFamilleView {
    id: root
    property string mode: "new"
    property var recordId: null
    property var originalValues: ({})
    signal backRequested
    signal saveRequested(var record)
    signal saved
    // qmllint disable unqualified
    readonly property var backend: typeof nouvelleFamilleModel !== "undefined" ? nouvelleFamilleModel : null
    // qmllint enable unqualified
    busy: backend ? backend.busy : false
    Component.onCompleted: openRecord("new", {})

    function collect() {
        return {
            code: codeField.text.trim(),
            automaticCode: mode === "new",
            name: nameField.text.trim(),
            description: descriptionField.text.trim(),
            type: String(typeField.currentValue || "Marchandise"),
            vat: Number(vatField.currentValue || 0),
            stockTracked: stockCheck.checked
        };
    }
    function hasUnsavedChanges() {
        return JSON.stringify(collect()) !== JSON.stringify(originalValues);
    }
    function openRecord(action, record) {
        var value = record || {};
        mode = action;
        recordId = value.id === undefined ? null : value.id;
        codeField.text = value.code || "";
        codeField.readOnly = action === "new" && Boolean(backend);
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
        originalValues = collect();
        if (action === "new" && backend)
            backend.generateCode();
    }
    function requestBack() {
        if (hasUnsavedChanges())
            leaveWarning.open();
        else
            backRequested();
    }
    function requestSave() {
        var record = collect();
        if (!record.code || !record.name) {
            formError = qsTr("Le code et le nom de famille sont obligatoires.");
            return;
        }
        formError = "";
        record.id = recordId;
        record.mode = mode;
        if (backend)
            backend.saveFamily(record);
        else
            saveRequested(record);
    }
    function markSaved() {
        originalValues = collect();
        saved();
    }
    function applyGeneratedCode(code) {
        codeField.text = code;
        var baseline = Object.assign({}, originalValues);
        baseline.code = code;
        originalValues = baseline;
    }
    function discardUnsavedChanges() { originalValues = collect(); }

    Connections {
        target: root.backend
        function onValidationFailed(code) {
            root.formError = qsTr("Vérifiez les informations saisies.");
        }
        function onCodeGenerated(code) {
            if (root.mode !== "new")
                return;
            root.formError = "";
            root.applyGeneratedCode(code);
        }
        function onCodeGenerationFailed(code) {
            if (root.mode === "new")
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
    AzenzDialog {
        id: leaveWarning
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Quitter sans enregistrer cette famille ?")
        onAccepted: {
            root.discardUnsavedChanges();
            root.backRequested();
        }
    }
}
