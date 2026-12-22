import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: formatPage
    implicitHeight: contents.height + Theme.paddingLarge
    readonly property var doc: office.document
    readonly property bool sheet: doc.kind === "sheet"
    readonly property var format: doc.formatting || ({})
    readonly property var details: doc.details || ({})
    readonly property var sizes: [8, 9, 10, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26,
                                  28, 30, 32, 34, 36, 40, 44, 48, 54, 60, 66, 72, 96]

    function edit(command, args) {
        if (!office.busy)
            office.edit(command, args || [])
    }

    function pick(title, choices, value, command, searchable) {
        pageStack.push(choicePage, {title: title, choices: choices, currentValue: value,
                           searchable: !!searchable, choose: function(next) { edit(command, [next]) }})
    }

    function colour(title, current, reset, command) {
        pageStack.push(colourPage, {title: title, currentValue: current || "", resetText: reset,
                           choose: function(next) { edit(command, [next]) }})
    }

    Component { id: choicePage; ChoicePage {} }
    Component { id: colourPage; ColourPage {} }
    Component.onCompleted: office.edit("formatDetails", [])

    SilicaFlickable {
        anchors.fill: parent
        clip: true
        contentHeight: contents.height + Theme.paddingLarge
        Column {
            id: contents
            width: parent.width
            enabled: !office.busy
            SectionTitle { text: "Text" }
            ToolRow {
                title: "Font family"
                detail: format.FontName || "Choose"
                enabled: !!details.fonts && details.fonts.length > 0
                onClicked: pick(title, details.fonts, format.FontName, "setFontName", true)
            }
            ToolRow {
                title: "Font size"
                detail: format.FontSize ? format.FontSize + " pt" : "Choose"
                onClicked: pick(title, sizes.map(function(size) {
                    return {label: size + " pt", value: size}
                }), format.FontSize, "setFontSize")
            }
            Repeater {
                model: [
                    {label:"Bold", property:"Bold", command:"setBold"},
                    {label:"Italic", property:"Italic", command:"setItalic"},
                    {label:"Underline", property:"Underline", command:"setUnderline"},
                    {label:"Strikethrough", property:"Strikeout", command:"setStrikeout"},
                    {label:"Subscript", baseline:2, value:1, command:"setBaseline"},
                    {label:"Superscript", baseline:1, value:2, command:"setBaseline"}
                ]
                delegate: ToolRow {
                    title: modelData.label
                    visible: !formatPage.sheet || modelData.baseline === undefined
                    selected: modelData.baseline === undefined ? !!format[modelData.property]
                                                               : format.VertAlign === modelData.baseline
                    detail: selected ? "On" : "Off"
                    onClicked: formatPage.edit(modelData.command, [
                        modelData.value === undefined ? !selected : selected ? 0 : modelData.value
                    ])
                }
            }
            ToolRow {
                title: "Text colour"
                detail: format.Color ? "#" + format.Color : "Automatic"
                onClicked: colour(title, format.Color, "Automatic", "setTextColor")
            }
            ToolRow {
                title: sheet ? "Cell fill" : "Highlight"
                detail: format.Highlight ? "#" + format.Highlight : "None"
                onClicked: colour(title, format.Highlight, "No colour", sheet ? "setCellFill" : "setHighlight")
            }
            SectionTitle { text: "Paragraph"; visible: !sheet }
            ToolRow {
                title: "Paragraph style"
                visible: !sheet
                detail: format.Style || "Choose"
                enabled: !!details.styles && details.styles.length > 0
                onClicked: pick(title, details.styles, format.Style, "setStyle", true)
            }
            ToolRow {
                title: "Alignment"
                visible: !sheet
                onClicked: pick(title, [
                    {label:"Left", value:1}, {label:"Centre", value:2},
                    {label:"Right", value:0}, {label:"Justify", value:3}
                ], undefined, "setAlign")
            }
            ToolRow {
                title: "Line spacing"
                visible: !sheet
                onClicked: pageStack.push(choicePage, {title: title, choices: [
                    {label:"Single", value:1}, {label:"1.15 lines", value:1.15},
                    {label:"1.5 lines", value:1.5}, {label:"Double", value:2}
                ], choose: function(value) { edit("setLineSpacing", [1, value]) }})
            }
            ToolRow {
                title: "Lists"
                visible: !sheet
                onClicked: pageStack.push(choicePage, {title: title, choices: [
                    {label:"No list", value:-1}, {label:"Bulleted", value:0}, {label:"Numbered", value:1}
                ], currentValue: format.List, choose: function(value) { edit("setList", [value, 1]) }})
            }
            ToolRow {
                title: "Indent"
                visible: !sheet
                onClicked: pick(title, [
                    {label:"Increase indent", value:true}, {label:"Decrease indent", value:false}
                ], undefined, "indent")
            }
            ToolRow {
                title: "Clear formatting"
                visible: !sheet
                onClicked: edit("clearFormatting")
            }
            SectionTitle { text: "Cells"; visible: sheet && doc.format !== "csv" }
            ToolRow {
                title: "Number format"
                visible: sheet && doc.format !== "csv"
                onClicked: pick(title, [
                    {label:"General", value:0}, {label:"Number", value:1}, {label:"Currency", value:4},
                    {label:"Date", value:5}, {label:"Time", value:7}, {label:"Percentage", value:8},
                    {label:"Plain text", value:10}
                ], undefined, "setNumberFormatType")
            }
            ToolRow {
                title: "Decimal places"
                visible: sheet && doc.format !== "csv"
                onClicked: pick(title, [
                    {label:"Increase", value:true}, {label:"Decrease", value:false}
                ], undefined, "changeDecimals")
            }
            ToolRow {
                title: "Borders"
                visible: sheet && doc.format !== "csv"
                onClicked: pick(title, [
                    {label:"All", value:"all"}, {label:"Outer", value:"outer"}, {label:"Inner", value:"inner"},
                    {label:"Left", value:"left"}, {label:"Top", value:"top"},
                    {label:"Right", value:"right"}, {label:"Bottom", value:"bottom"}, {label:"None", value:"none"}
                ], undefined, "setBorders")
            }
            ToolRow {
                title: "Wrap text"
                visible: sheet && doc.format !== "csv"
                selected: !!format.Wrap
                detail: selected ? "On" : "Off"
                onClicked: edit("setWrap", [!selected])
            }
        }
        VerticalScrollDecorator {}
    }
}
