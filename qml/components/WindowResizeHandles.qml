import QtQuick
import "../theme"

Item {
    id: root
    property var targetWindow: null
    property bool animated: false
    property int activeEdges: 0
    property point pressPosition: Qt.point(0, 0)
    property rect pressGeometry: Qt.rect(0, 0, 0, 0)
    readonly property bool resizable: targetWindow !== null && targetWindow.visibility === Window.Windowed
    readonly property bool animateResize: animated && !Theme.reducedMotion
    visible: resizable
    z: 1000

    NumberAnimation { id: xMotion; target: root.targetWindow; property: "x"; duration: 90; easing.type: Easing.OutCubic }
    NumberAnimation { id: yMotion; target: root.targetWindow; property: "y"; duration: 90; easing.type: Easing.OutCubic }
    NumberAnimation { id: widthMotion; target: root.targetWindow; property: "width"; duration: 90; easing.type: Easing.OutCubic }
    NumberAnimation { id: heightMotion; target: root.targetWindow; property: "height"; duration: 90; easing.type: Easing.OutCubic }

    function animateTo(animation, current, destination) {
        animation.from = current;
        animation.to = destination;
        animation.restart();
    }

    function beginResize(area, mouse, edges) {
        if (!animateResize) {
            targetWindow.startSystemResize(edges);
            return;
        }
        activeEdges = edges;
        pressPosition = area.mapToGlobal(mouse.x, mouse.y);
        pressGeometry = Qt.rect(targetWindow.x, targetWindow.y,
                                targetWindow.width, targetWindow.height);
    }

    function dragResize(area, mouse) {
        if (!activeEdges)
            return;
        var pointer = area.mapToGlobal(mouse.x, mouse.y);
        var dx = pointer.x - pressPosition.x;
        var dy = pointer.y - pressPosition.y;
        if (activeEdges & Qt.LeftEdge) {
            var leftWidth = Math.max(targetWindow.minimumWidth, pressGeometry.width - dx);
            animateTo(xMotion, targetWindow.x, pressGeometry.x + pressGeometry.width - leftWidth);
            animateTo(widthMotion, targetWindow.width, leftWidth);
        } else if (activeEdges & Qt.RightEdge) {
            animateTo(widthMotion, targetWindow.width,
                      Math.max(targetWindow.minimumWidth, pressGeometry.width + dx));
        }
        if (activeEdges & Qt.TopEdge) {
            var topHeight = Math.max(targetWindow.minimumHeight, pressGeometry.height - dy);
            animateTo(yMotion, targetWindow.y, pressGeometry.y + pressGeometry.height - topHeight);
            animateTo(heightMotion, targetWindow.height, topHeight);
        } else if (activeEdges & Qt.BottomEdge) {
            animateTo(heightMotion, targetWindow.height,
                      Math.max(targetWindow.minimumHeight, pressGeometry.height + dy));
        }
    }

    MouseArea {
        id: leftEdge
        anchors { left: parent.left; top: parent.top; bottom: parent.bottom; topMargin: 12; bottomMargin: 12 }
        width: 6
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        onPressed: function(mouse) { root.beginResize(leftEdge, mouse, Qt.LeftEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(leftEdge, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: rightEdge
        anchors { right: parent.right; top: parent.top; bottom: parent.bottom; topMargin: 12; bottomMargin: 12 }
        width: 6
        hoverEnabled: true
        cursorShape: Qt.SizeHorCursor
        onPressed: function(mouse) { root.beginResize(rightEdge, mouse, Qt.RightEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(rightEdge, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: topEdge
        anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: 12; rightMargin: 12 }
        height: 6
        hoverEnabled: true
        cursorShape: Qt.SizeVerCursor
        onPressed: function(mouse) { root.beginResize(topEdge, mouse, Qt.TopEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(topEdge, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: bottomEdge
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 12; rightMargin: 12 }
        height: 6
        hoverEnabled: true
        cursorShape: Qt.SizeVerCursor
        onPressed: function(mouse) { root.beginResize(bottomEdge, mouse, Qt.BottomEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(bottomEdge, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: topLeft
        anchors { left: parent.left; top: parent.top }
        width: 12; height: 12
        hoverEnabled: true
        cursorShape: Qt.SizeFDiagCursor
        onPressed: function(mouse) { root.beginResize(topLeft, mouse, Qt.LeftEdge | Qt.TopEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(topLeft, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: topRight
        anchors { right: parent.right; top: parent.top }
        width: 12; height: 12
        hoverEnabled: true
        cursorShape: Qt.SizeBDiagCursor
        onPressed: function(mouse) { root.beginResize(topRight, mouse, Qt.RightEdge | Qt.TopEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(topRight, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: bottomLeft
        anchors { left: parent.left; bottom: parent.bottom }
        width: 12; height: 12
        hoverEnabled: true
        cursorShape: Qt.SizeBDiagCursor
        onPressed: function(mouse) { root.beginResize(bottomLeft, mouse, Qt.LeftEdge | Qt.BottomEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(bottomLeft, mouse); }
        onReleased: root.activeEdges = 0
    }
    MouseArea {
        id: bottomRight
        anchors { right: parent.right; bottom: parent.bottom }
        width: 12; height: 12
        hoverEnabled: true
        cursorShape: Qt.SizeFDiagCursor
        onPressed: function(mouse) { root.beginResize(bottomRight, mouse, Qt.RightEdge | Qt.BottomEdge); }
        onPositionChanged: function(mouse) { if (pressed) root.dragResize(bottomRight, mouse); }
        onReleased: root.activeEdges = 0
    }
}
