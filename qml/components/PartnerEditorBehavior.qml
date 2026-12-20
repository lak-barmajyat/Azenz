import QtQuick

Item {
    id: root
    anchors.fill: parent
    property var view: null
    property string mode: "new"
    property var recordId: null
    property string generatedCode: ""
    signal backRequested
    signal saveRequested(var record)
    signal saved

    function collect() {
        return {
            code: view.codeField.text.trim(),
            automaticCode: mode === "new" && view.codeField.text.trim() === generatedCode,
            name: view.companyField.text.trim(),
            commercialName: view.tradeNameField.text.trim(),
            phone: view.phoneField.text.trim(),
            secondaryPhone: view.secondaryPhoneField.text.trim(),
            email: view.emailField.text.trim(),
            address: view.addressField.text.trim(),
            postalCode: view.postalCodeField.text.trim(),
            city: view.cityField.text.trim(),
            taxId: view.taxIdField.text.trim(),
            ice: view.iceField.text.trim(),
            comment: view.commentField.text.trim()
        };
    }
    function hasUnsavedChanges() {
        return view.backend ? view.backend.dirty : false;
    }
    function openRecord(action, record) {
        var value = record || {};
        mode = action;
        recordId = value.id === undefined ? null : value.id;
        generatedCode = "";
        view.codeField.text = value.code || "";
        view.companyField.text = value.name || "";
        view.tradeNameField.text = value.commercialName || "";
        view.phoneField.text = value.phone || "";
        view.secondaryPhoneField.text = value.secondaryPhone || "";
        view.emailField.text = value.email || "";
        view.addressField.text = value.address || "";
        view.postalCodeField.text = value.postalCode || "";
        view.cityField.text = value.city || "";
        view.taxIdField.text = value.taxId || "";
        view.iceField.text = value.ice || "";
        view.commentField.text = value.comment || "";
        view.formError = "";
        dirtyBinding.captureBaseline();
    }
    function requestBack() {
        backRequested();
    }
    function requestSave() {
        if (view.busy)
            return false;
        var record = collect();
        if (!record.code || !record.name) {
            view.formError = qsTr("Le code et la raison sociale sont obligatoires.");
            return false;
        }
        view.formError = "";
        record.id = recordId;
        record.mode = mode;
        saveRequested(record);
        return true;
    }
    function markSaved() {
        dirtyBinding.captureBaseline();
        saved();
    }
    function applyGeneratedCode(code) {
        generatedCode = code;
        view.codeField.text = code;
        if (mode === "new")
            dirtyBinding.updateBaselineField("code", code);
    }
    function discardUnsavedChanges() {
        if (view.backend)
            dirtyBinding.discardChanges();
    }

    Connections {
        target: root.view ? root.view.codeField : null
        function onTrailingClicked() {
            if (root.view.backend)
                root.view.backend.generateCode();
        }
    }
    Connections {
        target: root.view ? root.view.backButton : null
        function onClicked() { root.requestBack(); }
    }
    Connections {
        target: root.view ? root.view.saveButton : null
        function onClicked() { root.requestSave(); }
    }
    DirtyFormBinding {
        id: dirtyBinding
        backend: root.view ? root.view.backend : null
        collectDraft: root.collect
    }
}
