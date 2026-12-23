import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: editor
    allowedOrientations: Orientation.All
    property string operation
    readonly property var range: office.document.sheetRange || []
    readonly property string currentColumn: (office.document.cellAddress || "").replace(/[0-9]+$/, "")
    readonly property var selectedColumns: columns.text.trim() ? columns.text.toUpperCase().split(/[, ]+/).map(columnIndex) : []
    readonly property int firstColumn: columnIndex(first.text)
    readonly property int secondColumn: columnIndex(second.text)
    readonly property bool validColumns: selectedColumns.every(withinSelection)
    canAccept: !office.busy && range.length === 4 && (operation === "sort"
        ? withinSelection(firstColumn) && (!second.text.trim() || withinSelection(secondColumn) && firstColumn !== secondColumn)
        : operation === "duplicates" ? validColumns : name.text.trim().length > 0)

    function columnIndex(value) {
        var letters = value.trim().toUpperCase()
        if (!/^[A-Z]{1,3}$/.test(letters))
            return -1
        var number = 0
        for (var index = 0; index < letters.length; index++)
            number = number * 26 + letters.charCodeAt(index) - 64
        return number - 1
    }

    function withinSelection(index) {
        return range.length === 4 && index >= range[0] && index <= range[2]
    }

    Component.onCompleted: {
        var index = columnIndex(currentColumn)
        if (withinSelection(index))
            first.text = currentColumn
    }

    onAccepted: {
        if (operation === "sort") {
            var keys = [{column:firstColumn, descending:descending.checked}]
            if (second.text.trim())
                keys.push({column:secondColumn, descending:secondDescending.checked})
            office.edit("officeFishSort", [keys, headers.checked])
        } else if (operation === "duplicates") {
            office.edit("officeFishRemoveDuplicates", [selectedColumns, headers.checked])
        } else {
            office.edit("officeFishDefineName", [name.text.trim()])
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            DialogHeader {
                title: editor.operation === "sort" ? "Sort selected rows"
                     : editor.operation === "duplicates" ? "Remove duplicates" : "Name selected range"
                acceptText: editor.operation === "sort" ? "Sort" : editor.operation === "duplicates" ? "Remove" : "Save"
            }
            TextField {
                id: first
                width: parent.width
                visible: editor.operation === "sort"
                label: "Sort by column"
                placeholderText: "A"
                errorHighlight: !!text.trim() && !editor.withinSelection(editor.firstColumn)
            }
            TextSwitch { id: descending; text: "Descending order"; visible: editor.operation === "sort" }
            TextField {
                id: second
                width: parent.width
                visible: editor.operation === "sort"
                label: "Then by column (optional)"
                placeholderText: "B"
                errorHighlight: !!text.trim() && (!editor.withinSelection(editor.secondColumn)
                    || editor.firstColumn === editor.secondColumn)
            }
            TextSwitch { id: secondDescending; text: "Descending for second column"; visible: second.visible && !!second.text.trim() }
            TextSwitch { id: headers; text: "First row contains headings"; checked: true; visible: editor.operation !== "name" }
            TextField {
                id: columns
                width: parent.width
                visible: editor.operation === "duplicates"
                label: "Compare columns (optional)"
                placeholderText: "All selected columns"
                errorHighlight: !editor.validColumns
            }
            TextField {
                id: name
                width: parent.width
                visible: editor.operation === "name"
                label: "Range name"
                placeholderText: "QuarterlySales"
                inputMethodHints: Qt.ImhNoAutoUppercase
            }
        }
        VerticalScrollDecorator {}
    }
}
