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
    Component.onCompleted: openRecord("new", {})

    function collect() {
        return {
            code: codeField.text.trim(),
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
        nameField.text = value.name || "";
        descriptionField.text = value.description || "";
        typeField.currentIndex = value.type === "Service" ? 1 : 0;
        var vatValues = [0, 7, 10, 14, 20];
        var index = vatValues.indexOf(Number(value.vat));
        vatField.currentIndex = index >= 0 ? index : 4;
        stockCheck.checked = value.stockTracked === undefined ? true : Boolean(value.stockTracked);
        formError = "";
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
            formError = qsTr("Le code et le nom de famille sont obligatoires.");
            return;
        }
        formError = "";
        record.id = recordId;
        record.mode = mode;
        saveRequested(record);
    }
    function markSaved() {
        originalValues = collect();
        saved();
    }
    function discardUnsavedChanges() { originalValues = collect(); }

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
