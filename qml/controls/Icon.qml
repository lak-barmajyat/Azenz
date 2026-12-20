import QtQuick
import "../theme"

// Inline vector icons; no network or icon-font dependency at runtime.
Item {
    id: root
    property string name: "info"
    property color color: Colors.textSecondary
    readonly property var geometryOffset: Icons.offsets[name] || [0, 0]
    implicitWidth: 18
    implicitHeight: 18
    Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectFit
        horizontalAlignment: Image.AlignHCenter
        verticalAlignment: Image.AlignVCenter
        source: "data:image/svg+xml;utf8," + encodeURIComponent('<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="' + root.color + '" stroke-width="1.7" stroke-linecap="round" stroke-linejoin="round"><g transform="translate(' + root.geometryOffset[0] + ' ' + root.geometryOffset[1] + ')">' + (Icons.paths[root.name] || Icons.paths.info) + '</g></svg>')
        sourceSize: Qt.size(root.width * 2, root.height * 2)
    }
}
