import QtQuick
import QtQuick.Dialogs
import "../../../qml/components"

NouvelArticleView {
    id: root
    property string mode: "new"
    property int articleId: 0
    property int pendingFamilyId: 0
    property real panStartX: 0
    property real panStartY: 0
    property real panStartOffsetX: 0
    property real panStartOffsetY: 0
    property var originalValues: ({})
    signal backRequested
    signal familyRequested
    signal saveRequested(var article)
    signal saved

    // qmllint disable unqualified
    readonly property var backend: typeof nouvelArticleModel !== "undefined" ? nouvelArticleModel : null
    // qmllint enable unqualified

    familyOptions: backend ? backend.families : []
    busy: backend ? backend.busy : false

    typeOptions: [
        {text: qsTr("Marchandise"), value: "PRODUIT"},
        {text: qsTr("Service"), value: "SERVICE"},
        {text: qsTr("Numérique"), value: "NUMERIQUE"},
        {text: qsTr("Matière première"), value: "MATIERE_PREMIERE"}
    ]
    vatOptions: [
        {text: qsTr("0 %"), value: 0},
        {text: qsTr("7 %"), value: 7},
        {text: qsTr("10 %"), value: 10},
        {text: qsTr("14 %"), value: 14},
        {text: qsTr("20 %"), value: 20}
    ]
    Component.onCompleted: {
        originalValues = collect();
        if (backend)
            backend.loadFamilies();
    }

    function numberValue(field) {
        var value = Number.fromLocaleString(Qt.locale("fr_FR"), field.text || "0");
        return isFinite(value) ? value : 0;
    }
    function collect() {
        return {
            id: articleId,
            code: codeField.text.trim(),
            designation: designationField.text.trim(),
            familyId: familyField.currentValue,
            type: typeField.currentValue,
            trackStock: stockCheck.checked,
            minimumStock: numberValue(minimumStockField),
            vat: vatField.currentValue,
            purchaseHt: numberValue(purchaseHtField),
            purchaseTtc: numberValue(purchaseTtcField),
            saleHt: numberValue(saleHtField),
            saleTtc: numberValue(saleTtcField),
            imageUrl: imageSource
        };
    }
    function hasUnsavedChanges() {
        return JSON.stringify(collect()) !== JSON.stringify(originalValues);
    }
    function optionIndex(options, value) {
        return options.findIndex(function(option) { return option.value === value; });
    }
    function decimalText(value) {
        return Number(value || 0).toLocaleString(Qt.locale("fr_FR"), "f", 2);
    }
    function clampImageOffsets() {
        var contentWidth = Math.max(0, imageViewport.width - 16);
        var contentHeight = Math.max(0, imageViewport.height - 16);
        imageOffsetX = Math.max(-contentWidth * (imageZoom - 1), Math.min(0, imageOffsetX));
        imageOffsetY = Math.max(-contentHeight * (imageZoom - 1), Math.min(0, imageOffsetY));
    }
    function setImageZoom(value, anchorX, anchorY) {
        var nextZoom = Math.max(1.0, Math.min(5.0, value));
        if (nextZoom === imageZoom)
            return;
        var x = anchorX === undefined ? imageViewport.width / 2 : anchorX;
        var y = anchorY === undefined ? imageViewport.height / 2 : anchorY;
        var ratio = nextZoom / imageZoom;
        imageOffsetX = x - 8 - (x - 8 - imageOffsetX) * ratio;
        imageOffsetY = y - 8 - (y - 8 - imageOffsetY) * ratio;
        imageZoom = nextZoom;
        clampImageOffsets();
    }
    function beginImagePan(mouse) {
        panStartX = mouse.x;
        panStartY = mouse.y;
        panStartOffsetX = imageOffsetX;
        panStartOffsetY = imageOffsetY;
    }
    function updateImagePan(mouse) {
        if (!(mouse.buttons & (Qt.LeftButton | Qt.MiddleButton)))
            return;
        imageOffsetX = panStartOffsetX + mouse.x - panStartX;
        imageOffsetY = panStartOffsetY + mouse.y - panStartY;
        clampImageOffsets();
    }
    function openArticle(action, article) {
        var record = article || {};
        mode = action;
        articleId = record.id || 0;
        pendingFamilyId = Number(record.familyId || 0);
        codeField.text = record.code || "";
        designationField.text = record.designation || "";
        familyField.currentIndex = optionIndex(familyOptions, pendingFamilyId);
        typeField.currentIndex = Math.max(0, optionIndex(typeOptions, record.type || "PRODUIT"));
        stockCheck.checked = record.trackStock !== false;
        minimumStockField.text = decimalText(record.minimumStock);
        vatField.currentIndex = Math.max(0, optionIndex(vatOptions, record.vat === undefined ? 20 : record.vat));
        purchaseHtField.text = decimalText(record.purchaseHt);
        purchaseTtcField.text = decimalText(record.purchaseTtc);
        saleHtField.text = decimalText(record.saleHt);
        saleTtcField.text = decimalText(record.saleTtc);
        imageSource = record.imageUrl || "";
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
        if (!codeField.text.trim() || !designationField.text.trim()) {
            formError = qsTr("Renseignez le code article et la désignation.");
            codeField.validationState = codeField.text.trim() ? "default" : "error";
            designationField.validationState = designationField.text.trim() ? "default" : "error";
            return;
        }
        codeField.validationState = "default";
        designationField.validationState = "default";
        formError = "";
        if (backend)
            backend.saveArticle(collect());
        else
            saveRequested(collect());
    }
    function saveCompleted() {
        originalValues = collect();
        saved();
    }

    Connections {
        target: root.backend
        function onFamiliesChanged() {
            root.familyField.currentIndex = root.optionIndex(
                root.familyOptions, root.pendingFamilyId
            );
            root.originalValues = root.collect();
        }
        function onLookupsFailed(code) {
            root.formError = qsTr("Impossible de charger les familles d'articles.");
        }
        function onValidationFailed(code) {
            root.formError = qsTr("Vérifiez les informations saisies.");
        }
        function onSaveFailed(code) {
            root.formError = code === "duplicate_code"
                    ? qsTr("Ce code article existe déjà.")
                    : code === "invalid_family" ? qsTr("La famille sélectionnée n'existe plus.")
                    : code === "invalid_vat" ? qsTr("Le taux de TVA sélectionné n'existe pas.")
                    : code === "not_found" ? qsTr("L'article à modifier n'existe plus.")
                    : qsTr("Impossible d'enregistrer l'article.");
        }
        function onArticleSaved(articleId) {
            root.articleId = articleId;
            root.saveCompleted();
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
    Connections {
        target: root.addFamilyButton
        function onClicked() { root.familyRequested(); }
    }
    Connections {
        target: root.imageButton
        function onClicked() { imageDialog.open(); }
    }
    Connections {
        target: root.emptyImageButton
        function onClicked() { imageDialog.open(); }
    }
    Connections {
        target: root.imageZoomInButton
        function onClicked() { root.setImageZoom(root.imageZoom + 0.25); }
    }
    Connections {
        target: root.imageZoomOutButton
        function onClicked() { root.setImageZoom(root.imageZoom - 0.25); }
    }
    Connections {
        target: root.imagePanArea
        function onPressed(mouse) { root.beginImagePan(mouse); }
        function onPositionChanged(mouse) { root.updateImagePan(mouse); }
    }
    WheelHandler {
        id: imageWheelHandler
        parent: root.imageViewport
        target: null
        enabled: root.imageSource !== ""
        onWheel: function(event) {
            if (!(event.modifiers & Qt.ControlModifier)) {
                event.accepted = false;
                return;
            }
            root.setImageZoom(
                root.imageZoom + (event.angleDelta.y > 0 ? 0.25 : -0.25),
                imageWheelHandler.point.position.x,
                imageWheelHandler.point.position.y
            );
            event.accepted = true;
        }
    }
    onImageSourceChanged: {
        imageZoom = 1.0;
        imageOffsetX = 0;
        imageOffsetY = 0;
    }
    FileDialog {
        id: imageDialog
        title: qsTr("Sélectionner une image de l'article")
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("Images (*.png *.jpg *.jpeg)")]
        onAccepted: root.imageSource = selectedFile.toString()
    }
    AzenzDialog {
        id: leaveWarning
        dialogType: "warning"
        title: qsTr("Modifications non enregistrées")
        message: qsTr("Quitter sans enregistrer cet article ?")
        onAccepted: {
            root.originalValues = root.collect();
            root.backRequested();
        }
    }
}
