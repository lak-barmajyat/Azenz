import QtQuick
import "../controls"
import "../theme"

Rectangle {
    id: root
    property var documentTypes: []
    property bool showPartyFilters: false
    property string partyCodePlaceholder: ""
    property string partyPlaceholder: ""
    property string codeObjectName: ""
    property string fromDateObjectName: ""
    property string toDateObjectName: ""
    property string applyObjectName: ""
    property string resetObjectName: ""
    property alias codeFilter: codeFilter
    property alias partyCodeFilter: partyCodeFilter
    property alias partyFilter: partyFilter
    property alias typeFilter: typeFilter
    property alias fromDate: fromDate
    property alias toDate: toDate
    property alias applyButton: actions.applyButton
    property alias resetButton: actions.resetButton
    readonly property int fieldCount: showPartyFilters ? 6 : 4
    readonly property real fieldsWidth: codeFilter.width + typeFilter.width
                                        + fromDate.width + toDate.width
                                        + (showPartyFilters ? partyCodeFilter.width + partyFilter.width : 0)

    implicitHeight: filters.implicitHeight + 20
    color: Colors.canvas
    border.color: Colors.border

    Flow {
        id: filters
        flow: Flow.LeftToRight
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 10
        spacing: 8

        AzenzTextField {
            id: codeFilter
            objectName: root.codeObjectName
            width: 140
            height: 30
            placeholderText: qsTr("Code document")
        }
        AzenzTextField {
            id: partyCodeFilter
            visible: root.showPartyFilters
            width: 140
            height: 30
            placeholderText: root.partyCodePlaceholder
        }
        AzenzTextField {
            id: partyFilter
            visible: root.showPartyFilters
            width: 180
            height: 30
            placeholderText: root.partyPlaceholder
        }
        AzenzComboBox {
            id: typeFilter
            width: 160
            height: 30
            model: root.documentTypes
            currentIndex: 0
        }
        DateInput {
            id: fromDate
            objectName: root.fromDateObjectName
            width: 138
            height: 30
        }
        DateInput {
            id: toDate
            objectName: root.toDateObjectName
            width: 138
            height: 30
        }
        Item {
            width: filters.width >= root.fieldsWidth + actions.implicitWidth
                   + root.fieldCount * filters.spacing
                   ? filters.width - root.fieldsWidth - root.fieldCount * filters.spacing
                   : filters.width
            height: 30
            FilterActions {
                id: actions
                anchors.right: parent.right
                width: Math.min(implicitWidth, parent.width)
                height: parent.height
                applyObjectName: root.applyObjectName
                resetObjectName: root.resetObjectName
            }
        }
    }
}
