import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: tools
    implicitHeight: contents.height + Theme.paddingLarge
    readonly property var doc: office.document
    readonly property bool sheet: doc.kind === "sheet"
    readonly property bool rich: !sheet && doc.format !== "txt"
    readonly property bool workbook: sheet && !doc.delimited
    readonly property var structure: doc.structure || ({})
    readonly property var details: doc.details || ({})
    property var chooseFunction
    property var chooseSelection
    signal dismiss()

    function edit(command, args) {
        if (!office.busy)
            office.edit(command, args || [])
    }

    function pick(title, choices, command) {
        pageStack.push(choicePage, {title: title, choices: choices,
                           choose: function(value) { edit(command, [value]) }})
    }

    Component { id: choicePage; ChoicePage {} }
    Component { id: searchPage; SearchPage {} }
    Component { id: measurement; MeasurementDialog {} }
    Component { id: pageSetup; PageSetup {} }
    Component {
        id: mergeDialog
        Dialog {
            allowedOrientations: Orientation.All
            readonly property var check: tools.details.mergeCheck || ({})
            canAccept: !office.busy && !!check.valid
            Component.onCompleted: tools.edit("mergeCheck")
            onAccepted: tools.edit("setMerge", [true, !!check.losesData])
            Column {
                width: parent.width
                DialogHeader { title: "Merge selected cells?"; acceptText: "Merge" }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.Wrap
                    text: office.busy ? "Checking the selection…"
                        : !check.valid ? "Select one rectangular range of at least two cells."
                        : check.losesData ? "Merging this range can remove values or comments. The first value is kept."
                        : "Combine the selected cells."
                }
            }
        }
    }
    Component {
        id: reviewAllDialog
        Dialog {
            allowedOrientations: Orientation.All
            property bool acceptingChanges: true
            canAccept: !office.busy
            onAccepted: tools.edit("reviewAction", [acceptingChanges ? "acceptAll" : "rejectAll"])
            Column {
                width: parent.width
                DialogHeader {
                    title: acceptingChanges ? "Accept all tracked changes?" : "Reject all tracked changes?"
                    acceptText: acceptingChanges ? "Accept all" : "Reject all"
                }
            }
        }
    }
    Component {
        id: tableDialog
        Dialog {
            allowedOrientations: Orientation.All
            // Pass only positive integers that JavaScript can represent exactly.
            function validDimension(text) {
                return /^[1-9][0-9]*$/.test(text) && Number(text) <= 9007199254740991
            }
            canAccept: !office.busy && validDimension(columns.text) && validDimension(rows.text)
            onAccepted: tools.edit("insertTable", [Number(columns.text), Number(rows.text)])
            Column {
                width: parent.width
                DialogHeader { title: "Insert table"; acceptText: "Insert" }
                TextField {
                    id: columns
                    width: parent.width
                    label: "Columns"
                    text: "2"
                    inputMethodHints: Qt.ImhDigitsOnly
                    softwareInputPanelEnabled: true
                }
                TextField {
                    id: rows
                    width: parent.width
                    label: "Rows"
                    text: "2"
                    inputMethodHints: Qt.ImhDigitsOnly
                    softwareInputPanelEnabled: true
                }
            }
        }
    }
    Component {
        id: sheetName
        Dialog {
            property bool renaming: false
            readonly property string entered: nameField.text.trim()
            readonly property bool duplicate: (tools.doc.sheets || []).some(function(item, index) {
                return item.name.toLowerCase() === entered.toLowerCase() && (!renaming || index !== tools.doc.activeSheet)
            })
            allowedOrientations: Orientation.All
            canAccept: !office.busy && entered.length > 0 && entered.length <= 31 && !duplicate
                       && !/[\\/?*:\[\]]/.test(entered) && !/^'|'$/.test(entered)
            onAccepted: tools.edit(renaming ? "renameSheet" : "addSheet", [entered])
            Column {
                width: parent.width
                DialogHeader {
                    title: renaming ? "Rename sheet" : "Add sheet"
                    acceptText: renaming ? "Rename" : "Add"
                }
                TextField {
                    id: nameField
                    width: parent.width
                    label: "Sheet name"
                    placeholderText: label
                    text: renaming ? tools.doc.sheetName : ""
                    softwareInputPanelEnabled: true
                }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.WordWrap
                    text: duplicate ? "A sheet already has this name." : "Use up to 31 characters."
                    color: duplicate ? Theme.errorColor : Theme.secondaryColor
                }
            }
        }
    }
    Component {
        id: deleteSheet
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy
            onAccepted: tools.edit("deleteSheet")
            Column {
                width: parent.width
                DialogHeader { title: "Delete sheet?"; acceptText: "Delete" }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.WordWrap
                    textFormat: Text.PlainText
                    text: tools.doc.sheetName || ""
                }
            }
        }
    }
    Component {
        id: infoPage
        Page {
            allowedOrientations: Orientation.All
            property bool outline: false
            readonly property var counts: tools.details.statistics || ({})
            Component.onCompleted: tools.edit(outline ? "outline" : "statistics")
            SilicaListView {
                anchors.fill: parent
                header: Column {
                    width: parent.width
                    PageHeader { title: outline ? "Document outline" : "Word count" }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        visible: !office.busy && (!outline || !tools.details.outline || !tools.details.outline.length)
                        wrapMode: Text.WordWrap
                        text: outline ? "No headings in this document"
                              : counts.words === undefined ? "Word count unavailable"
                              : counts.words + " words\n" + counts.paragraphs + " paragraphs\n"
                                + counts.symbolsWithSpaces + " characters including spaces"
                    }
                }
                model: outline ? tools.details.outline || [] : []
                delegate: ToolRow {
                    width: ListView.view.width
                    title: modelData.text
                    detail: "Level " + (Number(modelData.level) + 1)
                    onClicked: {
                        tools.edit("gotoOutline", [modelData.index])
                        pageStack.pop()
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        clip: true
        contentHeight: contents.height + Theme.paddingLarge
        Column {
            id: contents
            width: parent.width
            enabled: !office.busy
            SectionTitle { text: "Find and select" }
            ToolRow { title: "Find and replace"; onClicked: pageStack.push(searchPage) }
            ToolRow {
                title: tools.sheet ? "Select cell range" : "Select text"
                onClicked: {
                    var choose = tools.chooseSelection
                    tools.dismiss()
                    choose()
                }
            }
            SectionTitle { text: "Document"; visible: !tools.sheet }
            ToolRow {
                title: "Word count"
                visible: !tools.sheet
                onClicked: pageStack.push(infoPage)
            }
            ToolRow {
                title: "Document outline"
                visible: tools.rich
                onClicked: pageStack.push(infoPage, {outline: true})
            }
            ToolRow {
                title: "Insert table"
                visible: tools.rich
                onClicked: pageStack.push(tableDialog)
            }
            ToolRow {
                title: "Table actions"
                visible: tools.rich && !!tools.structure.inTable
                onClicked: tools.pick(title, [
                    {label:"Insert row above", value:"rowAbove"}, {label:"Insert row below", value:"rowBelow"},
                    {label:"Insert column left", value:"columnLeft"}, {label:"Insert column right", value:"columnRight"},
                    {label:"Delete row", value:"deleteRow"}, {label:"Delete column", value:"deleteColumn"},
                    {label:"Merge cells", value:"merge"}, {label:"Split cell", value:"split"},
                    {label:"Select table", value:"select"}, {label:"Delete table", value:"deleteTable"}
                ], "tableAction")
            }
            ToolRow {
                title: "Insert break"
                visible: tools.rich
                onClicked: tools.pick(title, [
                    {label:"Line break", value:"line"}, {label:"Page break", value:"page"},
                    {label:"Column break", value:"column"}, {label:"Section break on next page", value:"sectionNextPage"},
                    {label:"Continuous section break", value:"sectionContinuous"}
                ], "insertBreak")
            }
            ToolRow { title: "Page setup"; visible: tools.rich; onClicked: pageStack.push(pageSetup) }
            ToolRow {
                title: "Insert or update table of contents"
                visible: tools.rich
                onClicked: pageStack.push(choicePage, {title:title, choices:[{label:"Insert", value:"addTableOfContents"},
                    {label:"Update", value:"updateTableOfContents"}], choose:function(command) { tools.edit(command) }})
            }
            ToolRow {
                title: "Footnotes and endnotes"
                visible: tools.rich
                onClicked: pageStack.push(choicePage, {title:title, choices:[{label:"Insert footnote", value:"addFootnote"},
                    {label:"Insert endnote", value:"addEndnote"}, {label:"Return to note reference", value:"endNoteEditing"}],
                    choose:function(command) { tools.edit(command) }})
            }
            SectionTitle { text: "Review"; visible: tools.rich }
            ToolRow {
                title: "Track changes"
                visible: tools.rich
                selected: !!tools.structure.trackChanges
                detail: selected ? "On" : "Off"
                onClicked: tools.edit("setTrackChanges", [!selected])
            }
            ToolRow {
                title: "Review changes"
                visible: tools.rich && !!tools.structure.hasChanges
                onClicked: tools.pick(title, [
                    {label:"Next change", value:"next"}, {label:"Previous change", value:"previous"},
                    {label:"Accept selected change", value:"accept"}, {label:"Reject selected change", value:"reject"}
                ], "reviewAction")
            }
            ToolRow {
                title: "Review display"
                visible: tools.rich
                onClicked: tools.pick(title, [{label:"Markup", value:0}, {label:"Final", value:1},
                    {label:"Original", value:2}], "setReviewMode")
            }
            ToolRow {
                title: "Accept all tracked changes"
                visible: tools.rich && !!tools.structure.hasChanges
                onClicked: pageStack.push(reviewAllDialog)
            }
            ToolRow {
                title: "Reject all tracked changes"
                visible: tools.rich && !!tools.structure.hasChanges
                onClicked: pageStack.push(reviewAllDialog, {acceptingChanges:false})
            }
            SectionTitle { text: "Cells"; visible: tools.sheet }
            ToolRow {
                title: "Insert function"
                visible: tools.sheet
                onClicked: {
                    var choose = tools.chooseFunction
                    tools.dismiss()
                    choose()
                }
            }
            ToolRow {
                title: "Insert rows or columns"
                visible: tools.sheet
                onClicked: tools.pick(title, [
                    {label:"Insert rows", value:4}, {label:"Insert columns", value:3}
                ], "insertCells")
            }
            ToolRow {
                title: "Delete rows or columns"
                visible: tools.sheet
                onClicked: tools.pick(title, [
                    {label:"Delete rows", value:4}, {label:"Delete columns", value:3}
                ], "deleteCells")
            }
            ToolRow {
                title: "Clear selected cells"
                visible: tools.sheet
                onClicked: tools.edit("clearCells")
            }
            ToolRow {
                title: "Fill selection"
                visible: tools.sheet
                onClicked: tools.edit("fillSelection")
            }
            ToolRow { title: "Merge selected cells"; visible: tools.workbook; onClicked: pageStack.push(mergeDialog) }
            ToolRow { title: "Unmerge selected cells"; visible: tools.workbook; onClicked: tools.edit("setMerge", [false, false]) }
            ToolRow {
                title: "Column width"
                visible: tools.workbook
                onClicked: {
                    var edges = tools.doc.columnEdges || []
                    var width = edges[tools.doc.column + 1] - edges[tools.doc.column]
                    var dialog = pageStack.push(measurement, {title:title, firstLabel:"Width (mm)",
                        initialFirst:width > 0 ? width : 20, minimum:0.1, maximum:1000})
                    dialog.applied.connect(function(value) { tools.edit("setColumnWidth", [value]) })
                }
            }
            ToolRow {
                title: "Row height"
                visible: tools.workbook
                onClicked: {
                    var edges = tools.doc.rowEdges || []
                    var height = edges[tools.doc.row + 1] - edges[tools.doc.row]
                    var dialog = pageStack.push(measurement, {title:title, firstLabel:"Height (mm)",
                        initialFirst:height > 0 ? height : 5, minimum:0.36, maximum:144.46})
                    dialog.applied.connect(function(value) { tools.edit("setRowHeight", [value]) })
                }
            }
            ToolRow {
                title: "Row visibility"
                visible: tools.workbook
                onClicked: tools.pick(title, [{label:"Hide selected rows", value:true},
                    {label:"Show rows in the selection", value:false}], "hideRows")
            }
            ToolRow {
                title: "Column visibility"
                visible: tools.workbook
                onClicked: tools.pick(title, [{label:"Hide selected columns", value:true},
                    {label:"Show columns in the selection", value:false}], "hideColumns")
            }
            ToolRow {
                title: "Fit column width to content"
                visible: tools.workbook
                onClicked: tools.edit("autoFitColumns")
            }
            SectionTitle { text: "Workbook"; visible: tools.workbook }
            ToolRow {
                title: "Freeze rows and columns"
                visible: tools.workbook
                detail: tools.doc.cellAddress || ""
                onClicked: tools.edit("freezePanes", [tools.doc.column, tools.doc.row])
            }
            ToolRow { title: "Freeze top row"; visible: tools.workbook; onClicked: tools.edit("freezePanes", [0, 1]) }
            ToolRow { title: "Freeze first column"; visible: tools.workbook; onClicked: tools.edit("freezePanes", [1, 0]) }
            ToolRow {
                title: "Unfreeze rows and columns"
                visible: tools.workbook
                onClicked: tools.edit("freezePanes", [0, 0])
            }
            ToolRow {
                title: "Add sheet"
                visible: tools.workbook
                onClicked: pageStack.push(sheetName)
            }
            ToolRow {
                title: "Rename sheet"
                visible: tools.workbook
                onClicked: pageStack.push(sheetName, {renaming: true})
            }
            ToolRow {
                title: "Delete current sheet"
                visible: tools.workbook
                enabled: (tools.doc.sheets || []).filter(function(item) { return !item.hidden }).length > 1
                onClicked: pageStack.push(deleteSheet)
            }
        }
        VerticalScrollDecorator {}
    }
}
