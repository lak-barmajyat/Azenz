import QtQuick

Item {
    id: root
    anchors.fill: parent
    property var view: null
    property string mode: "new"
    property var recordId: null
    property var originalValues: ({})
    signal backRequested
    signal saveRequested(var record)
    signal saved

    function collect() {
        return {
            code: view.codeField.text.trim(),
            automaticCode: mode === "new",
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
        return JSON.stringify(collect()) !== JSON.stringify(originalValues);
    }
    function openRecord(action, record) {
        var value = record || {};
        mode = action;
        recordId = value.id === undefined ? null : value.id;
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
        originalValues = collect();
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
            view.formError = qsTr("Le code et la raison sociale sont obligatoires.");
            return;
        }
        view.formError = "";
        record.id = recordId;
        record.mode = mode;
        saveRequested(record);
    }
    function markSaved() {
        originalValues = collect();
        saved();
    }
    function applyGeneratedCode(code) {
        view.codeField.text = code;
        var baseline = Object.assign({}, originalValues);
        baseline.code = code;
        originalValues = baseline;
    }
    function discardUnsavedChanges() {
        originalValues = collect();
    }

    Connections {
        target: root.view ? root.view.backButton : null
        function onClicked() { root.requestBack(); }
    }
    Connections {
        target: root.view ? root.view.saveButton : null
        function onClicked() { root.requestSave(); }
    }
    AzenzDialog {
        id: leaveWarning
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Quitter sans enregistrer les modifications ?")
        onAccepted: {
            root.discardUnsavedChanges();
            root.backRequested();
        }
    }
}
