pragma ComponentBehavior: Bound
import QtQuick
import "../theme"

Rectangle {
    id: root
    property var record: ({})
    property var columns: []
    property var displayColumns: columns
    property string density: Theme.densityFor(parent)
    property bool selected: false
    property bool focused: false
    property int focusedColumn: -1
    property bool selectable: true
    readonly property var wrapColumn: displayColumns.find(function (column) {
        return column.wrap === true || column.key === "description" || column.key === "designation";
    }) || null
    signal selectionToggled
    signal pressed(int modifiers)
    signal contextRequested(real x, real y)
    signal cellEdited(string key, var value)
    signal activated
    implicitHeight: Math.max(Theme.rowHeight(density), wrapMeasure.implicitHeight + 12)
    color: !enabled ? Colors.disabled : selected ? Colors.rowSelected : hover.hovered ? Colors.rowHover : "white"
    HoverHandler {
        id: hover
    }
    Text {
        id: wrapMeasure
        visible: false
        width: Math.max(1, root.wrapColumn ? root.wrapColumn.width - 20 : 1)
        text: root.wrapColumn ? String(root.record[root.wrapColumn.key] || "") : ""
        font.family: Typography.latin
        font.pixelSize: 12
        wrapMode: Text.Wrap
    }
    TapHandler {
        id: rowTap
        acceptedButtons: Qt.LeftButton
        onTapped: root.pressed(rowTap.point.modifiers)
        onDoubleTapped: root.activated()
    }
    TapHandler {
        acceptedButtons: Qt.RightButton
        onTapped: function (eventPoint) {
            root.contextRequested(eventPoint.position.x, eventPoint.position.y);
        }
    }
    Row {
        anchors.fill: parent
        DataGridSelectionCell {
            visible: root.selectable
            height: parent.height
            checked: root.selected
            onToggled: root.selectionToggled()
        }
        Repeater {
            model: root.columns
            DataGridCell {
                required property var modelData
                required property int index
                width: root.displayColumns[index].width || 140
                height: root.height
                value: root.record[modelData.key]
                wrapText: root.wrapColumn !== null && root.wrapColumn.key === modelData.key
                cellType: modelData.type || "text"
                suffix: modelData.suffix || ""
                alignment: modelData.alignment || (["currency", "int", "dec"].indexOf(cellType) >= 0 ? "right" : "left")
                statusVariant: root.record[modelData.variantKey || "statusVariant"] || "neutral"
                editable: modelData.editable === true
                focused: root.focused && root.focusedColumn === index
                onEditCommitted: function (value) {
                    root.cellEdited(modelData.key, value);
                }
            }
        }
    }
    Rectangle {
        width: 3
        height: parent.height
        color: Colors.accent
        visible: root.selected
    }
    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Colors.subtle
    }
    Item {
        anchors.fill: parent
        visible: root.focused
        z: 2
        Rectangle {
            anchors.top: parent.top
            width: parent.width
            height: 1
            color: Colors.navy
        }
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 1
            color: Colors.navy
        }
    }
}
