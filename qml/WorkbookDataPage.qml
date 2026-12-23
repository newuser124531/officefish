import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: data
    allowedOrientations: Orientation.All
    readonly property var workbook: (office.document.details || {}).workbookData || ({})
    readonly property var names: workbook.names || []
    readonly property var setup: workbook.setup || ({})
    readonly property var range: office.document.sheetRange || []
    readonly property bool hasRows: range.length === 4 && range[3] > range[1]
    property var revealSelection

    Component.onCompleted: office.edit("workbookData", [])

    Component { id: rangeDialog; WorkbookRangeDialog {} }
    Component { id: validation; WorkbookValidationPage {} }
    Component { id: pivot; WorkbookPivotPage {} }
    Component { id: choices; ChoicePage {} }
    Component {
        id: table
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy && data.hasRows
            onAccepted: office.edit("officeFishFormatTable", [headers.checked])
            Column {
                width: parent.width
                DialogHeader { title: "Format selection as a table"; acceptText: "Create table" }
                TextSwitch { id: headers; text: "First row contains headings"; checked: true }
            }
        }
    }
    Component {
        id: removeName
        Dialog {
            property var item
            allowedOrientations: Orientation.All
            canAccept: !!item && !office.busy
            onAccepted: office.edit("officeFishRemoveName", [item.index, item.name])
            DialogHeader { title: item ? "Remove %1?".arg(item.name) : "Remove name"; acceptText: "Remove" }
        }
    }

    function chooseName(deleting) {
        pageStack.push(choices, {
            title: deleting ? "Remove a named range" : "Go to named range",
            searchable: true,
            choices: names.map(function(item) { return {label:item.name, detail:item.address, value:item} }),
            choose:function(item) {
                if (deleting)
                    pageStack.push(removeName, {item:item})
                else {
                    var reveal = data.revealSelection
                    pageStack.pop()
                    if (reveal)
                        reveal()
                    office.edit("officeFishSelectName", [item.index, item.name])
                }
            }
        })
    }

    SilicaFlickable {
        anchors.fill: parent
        clip: true
        contentHeight: rows.height
        Column {
            id: rows
            width: parent.width
            PageHeader { title: "Workbook data" }
            enabled: !office.busy
            SectionTitle { text: "Rows and tables" }
            ToolRow { title: "Sort rows"; enabled: data.hasRows; onClicked: pageStack.push(rangeDialog, {operation:"sort"}) }
            ToolRow {
                title: "Toggle AutoFilter"
                detail: data.workbook.autoFilter || ""
                enabled: data.hasRows
                onClicked: office.edit("officeFishAutoFilter", ["toggle"])
            }
            ToolRow {
                title: "Filter to the selected cell’s value"
                enabled: !!data.workbook.autoFilter || !!data.workbook.dataInTable
                onClicked: office.edit("officeFishFilterValue", [])
            }
            ToolRow { title: "Clear filters"; onClicked: office.edit("officeFishAutoFilter", ["clear"]) }
            ToolRow { title: "Format as table"; enabled: data.hasRows; onClicked: pageStack.push(table) }
            ToolRow { title: "Remove duplicates"; enabled: data.hasRows; onClicked: pageStack.push(rangeDialog, {operation:"duplicates"}) }
            ToolRow {
                title: "Group or ungroup rows and columns"
                onClicked: pageStack.push(choices, {title:title, choices:[
                    {label:"Group rows", value:[false, true]}, {label:"Ungroup rows", value:[false, false]},
                    {label:"Group columns", value:[true, true]}, {label:"Ungroup columns", value:[true, false]}
                ], choose:function(value) { office.edit("officeFishGroupAxis", value) }})
            }
            ToolRow {
                title: "Create pivot table"
                enabled: data.hasRows && !data.workbook.pivot
                onClicked: pageStack.push(pivot, {columns:data.workbook.columns || []})
            }
            ToolRow {
                title: "Refresh pivot table"
                enabled: !!data.workbook.pivot
                onClicked: office.edit("officeFishRefreshPivot", [])
            }
            SectionTitle { text: "Cells and ranges" }
            ToolRow {
                title: "Conditional formatting"
                onClicked: pageStack.push(choices, {title:title, choices:[
                    {label:"Data bars", value:"bar"}, {label:"Colour scale", value:"scale"},
                    {label:"Icon set", value:"icons"}, {label:"Clear rules in selection", value:"clear"}
                ], choose:function(value) {
                    if (value === "clear")
                        office.edit("officeFishClearConditionalRules", [])
                    else
                        office.edit("officeFishConditionalRule", [value])
                }})
            }
            ToolRow { title: "Data validation"; onClicked: pageStack.push(validation) }
            ToolRow { title: "Name selection"; onClicked: pageStack.push(rangeDialog, {operation:"name"}) }
            ToolRow { title: "Go to named range"; enabled: data.names.length > 0; onClicked: data.chooseName(false) }
            ToolRow { title: "Remove a named range"; enabled: data.names.length > 0; onClicked: data.chooseName(true) }
            SectionTitle { text: "Worksheet display" }
            ToolRow {
                title: "Gridlines"
                detail: data.setup.gridlines ? "On" : "Off"
                selected: !!data.setup.gridlines
                onClicked: office.edit("setGridlines", [!data.setup.gridlines])
            }
            ToolRow {
                title: "Page orientation"
                detail: data.setup.landscape ? "Landscape" : "Portrait"
                onClicked: office.edit("setSheetPage", [{landscape:!data.setup.landscape}])
            }
        }
        VerticalScrollDecorator {}
    }
}
