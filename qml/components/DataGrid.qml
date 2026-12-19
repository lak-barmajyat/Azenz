pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as C
import "../controls"
import "../theme"

Rectangle {
    id: root
    property string density: Theme.densityFor(parent)
    property int rowHeight: Theme.rowHeight(density)
    property int headerHeight: Theme.headerHeight(density)
    property color headerBackground: Colors.navy
    property color headerForeground: "white"
    property bool compactEmptyState: false
    property string emptyTitle: qsTr("Aucun résultat")
    property color footerBackground: Colors.canvas
    property bool footerTopBorder: false
    property string footerSummary: qsTr("Lignes : %1 • Sélections : %2 • Affichage continu (%3 affichées sur %4)").arg(rows.length).arg(selectionCount).arg(rows.length).arg(totalCount)
    property string footerHint: qsTr("Défilement continu")
    property var rows: [] // Plain JS record array; replace after backend updates.
    property var columns: [] // {key, title, width, type, alignment, sortable, editable}
    property int defaultColumnWidth: 150
    property var resizedWidths: ({})
    readonly property var contentWidths: {
        var widths = ({});
        for (var column of columns) {
            var minimum = headerMetrics.advanceWidth(String(column.title || ""))
                          + (column.sortable === false ? 24 : 40);
            var wraps = column.wrap === true || column.key === "description" || column.key === "designation";
            for (var record of rows) {
                var value = cellText(column, record[column.key]);
                var parts = wraps ? value.split(/\s+/) : [value];
                for (var part of parts)
                    minimum = Math.max(minimum, cellMetrics.advanceWidth(part) + (column.type === "status" ? 32 : 20));
            }
            widths[column.key] = Math.ceil(minimum);
        }
        return widths;
    }
    property string idRole: "id"
    property string viewState: "default" // default, loading, empty, error
    property bool selectable: true
    property bool multiSelection: true
    property var selectedIds: []
    property int currentRow: -1
    property int currentColumn: 0
    property int totalCount: rows.length
    property bool serverSideSorting: false
    property bool loadingMore: false
    property string errorMessage: qsTr("Impossible de charger les données.")
    property int sortColumn: -1
    property string sortDirection: "asc"
    property real resizeStartWidth: 0
    property int selectionAnchor: -1
    readonly property int selectionCount: selectedIds.length
    readonly property int tableWidth: columns.reduce(function (sum, column) {
        return sum + root.baseWidth(column);
    }, selectable ? 36 : 0)
    readonly property var displayColumns: {
        var extra = Math.max(0, width - 2 - tableWidth);
        var fillIndex = columns.findIndex(function (column) {
            return column.fill && resizedWidths[column.key] === undefined;
        });
        if (fillIndex < 0)
            for (var i = columns.length - 1; i >= 0; --i)
                if (resizedWidths[columns[i].key] === undefined) {
                    fillIndex = i;
                    break;
                }
        if (fillIndex < 0)
            fillIndex = columns.length - 1;
        return columns.map(function (column, index) {
            return Object.assign({}, column, {
                width: root.baseWidth(column) + (index === fillIndex ? extra : 0)
            });
        });
    }
    readonly property var displayRows: {
        var result = rows.slice();
        if (!serverSideSorting && sortColumn >= 0 && sortColumn < columns.length) {
            var field = columns[sortColumn].key;
            var type = columns[sortColumn].type;
            result.sort(function (a, b) {
                var av = a[field], bv = b[field];
                if (type === "date") {
                    av = dateNumber(av);
                    bv = dateNumber(bv);
                }
                var order = typeof av === "number" && typeof bv === "number" ? av - bv : String(av || "").localeCompare(String(bv || ""));
                return sortDirection === "asc" ? order : -order;
            });
        }
        return result;
    }
    readonly property int eligibleCount: rows.filter(function (row) {
        return row.enabled !== false;
    }).length
    signal rowActivated(var record)
    signal contextMenuRequested(var record, real x, real y)
    signal cellEdited(var record, string key, var value)
    signal retryRequested
    signal loadMoreRequested
    signal sortRequested(string key, string direction)
    implicitWidth: 1080
    implicitHeight: Math.max(320, headerHeight + rows.length * rowHeight + footer.implicitHeight + 2)
    color: Colors.surface
    border.color: Colors.border
    radius: 6
    clip: true
    activeFocusOnTab: true
    FontMetrics { id: cellMetrics; font.family: Typography.latin; font.pixelSize: 12 }
    FontMetrics { id: headerMetrics; font.family: Typography.latin; font.pixelSize: 11; font.weight: Font.DemiBold }
    function rowId(record) {
        return record[idRole];
    }
    function cellText(column, value) {
        if (value === null || value === undefined)
            return "";
        if (column.type === "date" && value instanceof Date)
            return Qt.formatDate(value, "dd/MM/yyyy");
        if (typeof value === "number" && ["int", "dec", "currency"].indexOf(column.type) >= 0)
            return value.toLocaleString(Qt.locale("fr_FR"), "f", column.type === "int" ? 0 : 2)
                    + (column.suffix ? " " + column.suffix : "");
        return String(value) + (column.suffix ? " " + column.suffix : "");
    }
    function printableColumns() {
        return displayColumns.map(function (column) {
            return {
                key: column.key,
                title: column.title || column.key,
                width: column.width || defaultColumnWidth,
                alignment: column.alignment || "left"
            };
        });
    }
    function printableRows() {
        return displayRows.map(function (record) {
            var printable = {};
            for (var column of columns)
                printable[column.key] = cellText(column, record[column.key]);
            return printable;
        });
    }
    function baseWidth(column) {
        return Math.max(contentWidths[column.key] || 0,
                        resizedWidths[column.key] === undefined ? column.width || defaultColumnWidth : resizedWidths[column.key]);
    }
    function setColumnWidth(key, width) {
        var next = Object.assign({}, resizedWidths);
        next[key] = Math.max(contentWidths[key] || 64, width);
        resizedWidths = next;
    }
    function scrollHorizontally(event) {
        var pixelDelta = Math.abs(event.pixelDelta.x) > Math.abs(event.pixelDelta.y)
                       ? event.pixelDelta.x : event.pixelDelta.y;
        var angleDelta = Math.abs(event.angleDelta.x) > Math.abs(event.angleDelta.y)
                       ? event.angleDelta.x : event.angleDelta.y;
        var delta = pixelDelta !== 0 ? pixelDelta : angleDelta / 3;
        if (delta === 0 || horizontal.contentWidth <= horizontal.width)
            return;
        horizontal.contentX = Math.max(0, Math.min(horizontal.contentWidth - horizontal.width,
                                                   horizontal.contentX - delta));
        event.accepted = true;
    }
    function dateNumber(value) {
        if (value instanceof Date)
            return value.getTime();
        var parts = String(value).split("/");
        return parts.length === 3 ? new Date(Number(parts[2]), Number(parts[1]) - 1, Number(parts[0])).getTime() : new Date(value).getTime();
    }
    function isSelected(record) {
        return selectedIds.indexOf(rowId(record)) >= 0;
    }
    function toggle(record) {
        if (!selectable || record.enabled === false)
            return;
        var id = rowId(record), values = selectedIds.slice(), i = values.indexOf(id);
        if (i >= 0)
            values.splice(i, 1);
        else if (multiSelection)
            values.push(id);
        else
            values = [id];
        selectedIds = values;
    }
    function focusRow(index) {
        currentRow = Math.max(0, Math.min(displayRows.length - 1, index));
        list.positionViewAtIndex(currentRow, ListView.Contain);
        forceActiveFocus();
    }
    function requestContext(index, x, y) {
        focusRow(index);
        contextMenuRequested(displayRows[index], x, y);
    }
    function requestMoreIfNeeded() {
        if (viewState !== "default" || loadingMore || rows.length >= totalCount)
            return;
        var remaining = list.contentHeight - list.contentY - list.height;
        if (remaining <= rowHeight * 5)
            loadMoreRequested();
    }
    onRowsChanged: {
        selectedIds = selectedIds.filter(function (id) {
            return rows.some(function (row) {
                return row[idRole] === id && row.enabled !== false;
            });
        });
        if (currentRow >= rows.length)
            currentRow = rows.length - 1;
    }
    Keys.onPressed: function (event) {
        if (viewState !== "default" || !displayRows.length)
            return;
        if (event.key === Qt.Key_Down)
            focusRow(currentRow + 1);
        else if (event.key === Qt.Key_Up)
            focusRow(currentRow - 1);
        else if (event.key === Qt.Key_Home)
            focusRow(0);
        else if (event.key === Qt.Key_End)
            focusRow(displayRows.length - 1);
        else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            currentColumn = Math.max(0, Math.min(columns.length - 1, currentColumn + (event.key === Qt.Key_Left ? -1 : 1)));
            var cellX = selectable ? 36 : 0;
            for (var c = 0; c < currentColumn; ++c)
                cellX += displayColumns[c].width || defaultColumnWidth;
            if (cellX < horizontal.contentX)
                horizontal.contentX = cellX;
            else if (cellX + (displayColumns[currentColumn].width || defaultColumnWidth) > horizontal.contentX + horizontal.width)
                horizontal.contentX = cellX + (displayColumns[currentColumn].width || defaultColumnWidth) - horizontal.width;
        } else if (event.key === Qt.Key_Space && currentRow >= 0)
            toggle(displayRows[currentRow]);
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && currentRow >= 0 && displayRows[currentRow].enabled !== false)
            rowActivated(displayRows[currentRow]);
        else if ((event.key === Qt.Key_Menu || event.key === Qt.Key_F10 && event.modifiers & Qt.ShiftModifier) && currentRow >= 0)
            requestContext(currentRow, 40, Math.max(headerHeight, (currentRow + 1) * rowHeight - list.contentY));
        else
            return;
        event.accepted = true;
    }
    Flickable {
        id: horizontal
        anchors.fill: parent
        anchors.bottomMargin: footer.height
        anchors.margins: 1
        contentWidth: Math.max(width, root.tableWidth)
        contentHeight: height
        flickableDirection: Flickable.HorizontalFlick
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        C.ScrollBar.horizontal: AzenzScrollBar {}
        WheelHandler {
            acceptedModifiers: Qt.ShiftModifier
            target: null
            onWheel: function (event) { root.scrollHorizontally(event); }
        }
        DataGridHeader {
            id: gridHeader
            headerBackground: root.headerBackground
            headerForeground: root.headerForeground
            columns: root.columns
            displayColumns: root.displayColumns
            density: root.density
            headerHeight: root.headerHeight
            selectable: root.selectable
            selectionState: root.selectionCount === 0 ? Qt.Unchecked : root.selectionCount === root.eligibleCount ? Qt.Checked : Qt.PartiallyChecked
            sortColumn: root.sortColumn
            sortDirection: root.sortDirection
            onSelectAllRequested: function (checked) {
                root.selectedIds = checked ? root.rows.filter(function (row) {
                    return row.enabled !== false;
                }).slice(0, root.multiSelection ? root.rows.length : 1).map(function (row) {
                    return root.rowId(row);
                }) : [];
            }
            onSortRequested: function (column) {
                root.sortDirection = root.sortColumn === column && root.sortDirection === "asc" ? "desc" : "asc";
                root.sortColumn = column;
                root.currentRow = -1;
                if (root.serverSideSorting)
                    root.sortRequested(root.columns[column].key, root.sortDirection);
            }
            onResizeStarted: function (column) {
                var displayed = root.displayColumns;
                root.resizeStartWidth = displayed[column].width || root.defaultColumnWidth;
                root.setColumnWidth(displayed[column].key, root.resizeStartWidth);
            }
            onResizeRequested: function (column, delta) {
                root.setColumnWidth(root.columns[column].key, root.resizeStartWidth + delta);
            }
        }
        ListView {
            id: list
            y: gridHeader.height
            width: horizontal.contentWidth
            height: horizontal.height - gridHeader.height - 8
            model: root.viewState === "default" ? root.displayRows : []
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            onContentYChanged: root.requestMoreIfNeeded()
            onMovementEnded: root.requestMoreIfNeeded()
            WheelHandler {
                acceptedModifiers: Qt.ShiftModifier
                target: null
                onWheel: function (event) { root.scrollHorizontally(event); }
            }
            C.ScrollBar.vertical: AzenzScrollBar {
                parent: root
                anchors.right: parent.right
                y: gridHeader.height
                height: list.height
            }
            delegate: DataGridRow {
                required property var modelData
                required property int index
                width: list.width
                height: implicitHeight
                density: root.density
                record: modelData
                columns: root.columns
                displayColumns: root.displayColumns
                selectable: root.selectable
                selected: root.isSelected(modelData)
                focused: root.activeFocus && root.currentRow === index
                focusedColumn: root.currentColumn
                enabled: modelData.enabled !== false
                onSelectionToggled: {
                    root.toggle(modelData);
                    root.focusRow(index);
                    root.selectionAnchor = index;
                }
                onPressed: function (modifiers) {
                    root.focusRow(index);
                    if (root.multiSelection && modifiers & Qt.ControlModifier) {
                        root.toggle(modelData);
                        root.selectionAnchor = index;
                    } else if (root.multiSelection && root.selectable && modifiers & Qt.ShiftModifier && root.selectionAnchor >= 0) {
                        root.selectedIds = root.displayRows.slice(Math.min(index, root.selectionAnchor), Math.max(index, root.selectionAnchor) + 1).filter(function (row) {
                            return row.enabled !== false;
                        }).map(function (row) {
                            return root.rowId(row);
                        });
                    } else {
                        if (root.selectable && modelData.enabled !== false)
                            root.selectedIds = [root.rowId(modelData)];
                        root.selectionAnchor = index;
                    }
                }
                onContextRequested: function (x, y) {
                    var point = mapToItem(root, x, y);
                    root.requestContext(index, point.x, point.y);
                }
                onCellEdited: function (key, value) {
                    root.cellEdited(modelData, key, value);
                }
                onActivated: root.rowActivated(modelData)
            }
        }
    }
    Loader {
        anchors.fill: parent
        anchors.topMargin: root.headerHeight
        anchors.bottomMargin: footer.height
        active: root.viewState !== "default" || root.rows.length === 0
        sourceComponent: root.viewState === "loading" ? loading : root.viewState === "error" ? error
                       : root.compactEmptyState ? compactEmpty : empty
    }
    Component {
        id: loading
        Skeleton {
            variant: "table"
            rows: 6
        }
    }
    Component {
        id: error
        EmptyState {
            title: root.errorMessage
            description: qsTr("Vérifiez la connexion ou réessayez.")
            iconName: "error"
            actionText: qsTr("Réessayer")
            onActionTriggered: root.retryRequested()
        }
    }
    Component {
        id: empty
        EmptyState {
            variant: "noResults"
        }
    }
    Component {
        id: compactEmpty
        Item {
            Row {
                anchors.centerIn: parent
                spacing: 8
                Icon {
                    name: "money"
                    width: 16
                    height: 16
                    color: Colors.textSecondary
                }
                Label {
                    text: root.emptyTitle
                    color: Colors.textSecondary
                    font.pixelSize: 12
                }
            }
        }
    }
    DataGridFooter {
        id: footer
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        recordCount: root.rows.length
        selectionCount: root.selectionCount
        totalCount: root.totalCount
        summaryText: root.footerSummary
        hintText: root.footerHint
        backgroundColor: root.footerBackground
        showTopBorder: root.footerTopBorder
    }
}
