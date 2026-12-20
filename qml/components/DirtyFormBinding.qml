import QtQuick

Item {
    id: root
    property var backend: null
    property var collectDraft: null
    property bool initialized: false
    readonly property var draft: collectDraft ? collectDraft() : ({})

    visible: false
    implicitWidth: 0
    implicitHeight: 0

    function captureBaseline() {
        if (!backend || !collectDraft)
            return;
        backend.captureBaseline(collectDraft());
        initialized = true;
    }
    function updateBaselineField(key, value) {
        if (backend)
            backend.updateBaselineField(key, value);
    }
    function discardChanges() {
        if (backend)
            backend.discardChanges();
    }
    onDraftChanged: {
        if (initialized && backend)
            backend.updateDraft(draft);
    }
}
