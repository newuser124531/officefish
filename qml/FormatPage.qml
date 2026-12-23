import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: formatPage
    implicitHeight: contents.height + Theme.paddingLarge
    readonly property var doc: office.document
    readonly property bool sheet: doc.kind === "sheet"
    readonly property bool slide: doc.kind === "slide"
    readonly property bool word: doc.kind === "word"
    readonly property bool workbook: sheet && !doc.delimited
    readonly property var format: doc.formatting || ({})
    readonly property var details: doc.details || ({})
    readonly property var sizes: [8, 9, 10, 10.5, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26,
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
                           themeColours: command === "setHighlight" ? [] : (details.themeColours || []),
                           linkTheme: word && command !== "setHighlight",
                           choose: function(next) { edit(command, [next]) }})
    }

    function chooseFont() {
        if (!word) {
            pick("Font family", details.fonts, format.FontName, "setFontName", true)
            return
        }
        var choices = []
        var groups = [{"name":"Document fonts", "names":details.documentFonts || []},
                      {"name":"Recently used", "names":window.recentWordFonts},
                      {"name":"Available fonts", "names":details.fonts || []}]
        groups.forEach(function(group) {
            group.names.forEach(function(name) {
                choices.push({label:name, value:name, group:group.name})
            })
        })
        pageStack.push(choicePage, {title:"Font family", choices:choices, currentValue:format.FontName,
            searchable:true, choose:function(name) {
                window.recentWordFonts = [name].concat(window.recentWordFonts.filter(function(font) {
                    return font !== name
                })).slice(0, 8)
                edit("setFontName", [name])
            }})
    }

    function measure(title, label, initial, min, max, command, scale) {
        var dialog = pageStack.push(measurement, {title:title, firstLabel:label, initialFirst:initial,
            minimum:min, maximum:max})
        dialog.applied.connect(function(value) { edit(command, [value * (scale || 1)]) })
    }

    Component { id: choicePage; ChoicePage {} }
    Component { id: colourPage; ColourPage {} }
    Component { id: measurement; MeasurementDialog {} }
    Component {
        id: bulletMarker
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy && marker.text.trim().length > 0
            onAccepted: edit("setBulletMarker", [marker.text.trim()])
            Column {
                width: parent.width
                DialogHeader { title: "Custom bullet"; acceptText: "Use bullet" }
                TextField {
                    id: marker
                    width: parent.width
                    label: "Marker"
                    text: "•"
                    maximumLength: 8
                    inputMethodHints: Qt.ImhNoAutoUppercase
                    softwareInputPanelEnabled: true
                }
            }
        }
    }
    Component {
        id: cellStylesPage
        StylePreviewPage {
            cells: true
            onSelectedStyle: edit("setCellStyle", [styleId])
        }
    }
    Component.onCompleted: office.edit("formatDetails", [])

    function chooseList() {
        var choices = [{label:"No list", value:-1}, {label:"Bulleted", value:0}, {label:"Numbered", value:1}]
        if (!slide)
            choices = choices.concat([
                {label:"Number styles", value:"numbers"}, {label:"Multilevel styles", value:"multilevel"},
                {label:"Custom bullet marker", value:"customMarker"},
                {label:"Restart numbering at…", value:"restartAt"},
                {label:"Increase list level", value:"levelUp"}, {label:"Decrease list level", value:"levelDown"},
                {label:"Continue numbering from the previous list", value:"continueNumbering"}
            ])
        pageStack.push(choicePage, {title:"Lists", choices:choices, currentValue:format.List, choose:function(value) {
            if (typeof value === "number") {
                edit("setList", [value, 1])
            } else if (value === "numbers" || value === "multilevel") {
                var labels = value === "numbers" ? ["A. B. C.", "a) b) c)", "a. b. c.", "1. 2. 3.",
                    "1) 2) 3)", "I. II. III.", "i. ii. iii."]
                    : ["1) / a) / i)", "1. / 1.1. / 1.1.1.", "Multilevel bullets", "Article and section",
                        "Chapter headings", "I. / A. / 1.", "Numbered headings"]
                pageStack.push(choicePage, {title:value === "numbers" ? "Number styles" : "Multilevel styles",
                    choices:labels.map(function(label, index) { return {label:label, value:index} }),
                    choose:function(index) { edit("setListPreset", [value, index]) }})
            } else if (value === "customMarker") {
                pageStack.push(bulletMarker)
            } else if (value === "restartAt") {
                var dialog = pageStack.push(measurement, {title:"Restart numbering", firstLabel:"Start at",
                    initialFirst:1, minimum:1, maximum:32767, integers:true})
                dialog.applied.connect(function(number) { edit("restartNumbering", [number]) })
            } else if (value === "levelUp" || value === "levelDown") {
                edit("indent", [value === "levelUp"])
            } else {
                edit(value)
            }
        }})
    }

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
                onClicked: chooseFont()
            }
            ToolRow {
                title: "Font size"
                detail: format.FontSize ? format.FontSize + " pt" : "Choose"
                onClicked: pageStack.push(choicePage, {title:title, choices: sizes.map(function(size) {
                    return {label: size + " pt", value: size}
                }).concat([{label:"Custom size…", value:0}]), currentValue:format.FontSize,
                    choose:function(size) {
                        if (size)
                            edit("setFontSize", [size])
                        else
                            measure("Font size", "Size (pt)", format.FontSize || 12, 8, 96, "setFontSize")
                    }})
            }
            Repeater {
                model: [
                    {label:"Bold", property:"Bold", command:"setBold"},
                    {label:"Italic", property:"Italic", command:"setItalic"},
                    {label:"Underline", property:"Underline", command:"setUnderline"},
                    {label:"Strikethrough", property:"Strikeout", command:"setStrikeout"},
                    {label:"All caps", property:"Caps", command:"setCaps", word:true},
                    {label:"Small caps", property:"SmallCaps", command:"setSmallCaps", word:true},
                    {label:"Subscript", baseline:2, value:1, command:"setBaseline"},
                    {label:"Superscript", baseline:1, value:2, command:"setBaseline"}
                ]
                delegate: ToolRow {
                    title: modelData.label
                    visible: !formatPage.sheet || (!modelData.word && modelData.baseline === undefined)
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
                title: "Change case"
                visible: !sheet && !slide
                onClicked: pick(title, [{label:"Sentence case", value:"sentence"}, {label:"lowercase", value:"lower"},
                    {label:"UPPERCASE", value:"upper"}, {label:"Capitalise Each Word", value:"title"},
                    {label:"Toggle case", value:"toggle"}], undefined, "changeLetterCase")
            }
            ToolRow {
                title: "Letter spacing"
                visible: !sheet && !slide
                onClicked: measure(title, "Spacing (pt)", (format.LetterSpacing || 0) * 72 / 25.4,
                    -20, 100, "setLetterSpacing", 25.4 / 72)
            }
            ToolRow {
                title: sheet ? "Cell fill" : "Highlight"
                detail: format.Highlight ? "#" + format.Highlight : "None"
                onClicked: colour(title, format.Highlight, "No colour", sheet ? "setCellFill" : "setHighlight")
            }
            SectionTitle { text: "Paragraph"; visible: !sheet }
            ToolRow {
                title: "Paragraph style"
                visible: !sheet && !slide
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
                    {label:"1.5 lines", value:1.5}, {label:"Double", value:2},
                    {label:"2.5 lines", value:2.5}, {label:"Triple", value:3}
                ], choose: function(value) { edit("setLineSpacing", [1, value]) }})
            }
            ToolRow {
                title: "Precise line spacing"
                visible: !sheet
                onClicked: pageStack.push(choicePage, {title: title, choices: [
                    {label:"At least", value:0}, {label:"Multiple", value:1}, {label:"Exactly", value:2}
                ], choose: function(rule) {
                    var dialog = pageStack.push(measurement, {title:"Line spacing",
                        firstLabel: rule === 1 ? "Lines" : "Points", initialFirst: rule === 1 ? 1 : 12,
                        minimum: 0.1, maximum: rule === 1 ? 10 : 600})
                    dialog.applied.connect(function(value) { edit("setLineSpacing", [rule, rule === 1 ? value : value * 25.4 / 72]) })
                }})
            }
            Column {
                width: parent.width
                visible: formatPage.word
                Repeater {
                    model: [{label:"Above paragraph", key:"SpacingBefore"}, {label:"Below paragraph", key:"SpacingAfter"}]
                    delegate: Row {
                        id: spacingRow
                        readonly property string spacingKey: modelData.key
                        x: Theme.horizontalPageMargin
                        width: contents.width - 2 * x
                        height: Theme.itemSizeExtraSmall
                        readonly property real points: Math.max(0, format[modelData.key] || 0) * 72 / 25.4
                        Label {
                            width: parent.width - 2 * Theme.itemSizeExtraSmall
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.label + " · " + parent.points.toFixed(1) + " pt"
                            elide: Text.ElideRight
                            font.pixelSize: Theme.fontSizeSmall
                        }
                        Repeater {
                            model: [-1, 1]
                            delegate: CompactButton {
                                width: Theme.itemSizeExtraSmall
                                text: modelData < 0 ? "−" : "+"
                                Accessible.name: (modelData < 0 ? "Decrease" : "Increase") + " paragraph spacing"
                                onClicked: {
                                    var before = Math.max(0, format.SpacingBefore || 0)
                                    var after = Math.max(0, format.SpacingAfter || 0)
                                    var delta = modelData * 6 * 25.4 / 72
                                    edit("setParagraphSpacing", [
                                        spacingRow.spacingKey === "SpacingBefore" ? Math.max(0, before + delta) : before,
                                        spacingRow.spacingKey === "SpacingAfter" ? Math.max(0, after + delta) : after])
                                }
                            }
                        }
                    }
                }
            }
            ToolRow {
                title: "Spacing before and after"
                visible: !sheet
                onClicked: {
                    var dialog = pageStack.push(measurement, {title:title, firstLabel:"Before (pt)", secondLabel:"After (pt)",
                        initialFirst: Math.max(0, format.SpacingBefore || 0) * 72 / 25.4,
                        initialSecond: Math.max(0, format.SpacingAfter || 0) * 72 / 25.4, maximum:600})
                    dialog.applied.connect(function(before, after) { edit("setParagraphSpacing", [before * 25.4 / 72, after * 25.4 / 72]) })
                }
            }
            ToolRow {
                title: "First-line or hanging indent"
                visible: !sheet && !slide
                onClicked: measure(title, "First line (mm, negative for hanging)", format.FirstLine || 0,
                    -200, 200, "setFirstLineIndent")
            }
            ToolRow {
                title: "Left indent"
                visible: !sheet && !slide
                onClicked: measure(title, "Left indent (mm)", format.IndentLeft || 0, -200, 200, "setLeftIndent")
            }
            ToolRow {
                title: "Right indent"
                visible: !sheet && !slide
                onClicked: measure(title, "Right indent (mm)", format.IndentRight || 0, -200, 200, "setRightIndent")
            }
            ToolRow {
                title: "Paragraph background"
                visible: !sheet && !slide
                detail: format.Shading ? "#" + format.Shading : "None"
                onClicked: colour(title, format.Shading, "No colour", "setParagraphShading")
            }
            ToolRow {
                title: "Reading direction"
                visible: (!sheet && !slide) || workbook
                onClicked: pick(title, [{label:"Left to right", value:false}, {label:"Right to left", value:true}],
                    sheet ? undefined : !!format.Rtl, "setRtl")
            }
            Row {
                width: parent.width
                visible: formatPage.word
                height: visible ? Theme.itemSizeExtraSmall : 0
                Repeater {
                    model: [{label:"Bullets", type:0}, {label:"Numbers", type:1},
                            {label:"− Indent", indent:false}, {label:"+ Indent", indent:true}]
                    delegate: CompactButton {
                        width: contents.width / 4
                        height: Theme.itemSizeExtraSmall
                        text: modelData.label
                        primary: modelData.type !== undefined && format.List === modelData.type
                        onClicked: {
                            if (modelData.type !== undefined)
                                edit("setList", [primary ? -1 : modelData.type, primary ? -1 : 1])
                            else
                                edit("indent", [modelData.indent])
                        }
                    }
                }
            }
            ToolRow {
                title: "Lists"
                visible: !sheet
                onClicked: chooseList()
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
            SectionTitle { text: "Paragraph options"; visible: !sheet && !slide }
            Repeater {
                model: !sheet && !slide ? [
                    {name:"Contextual spacing", id:"contextualSpacing", field:"ContextualSpacing"},
                    {name:"Page break before", id:"pageBreakBefore", field:"PageBreakBefore"},
                    {name:"Widow and orphan control", id:"widowControl", field:"WidowControl"},
                    {name:"Keep lines together", id:"keepLines", field:"KeepLines"},
                    {name:"Keep with next", id:"keepNext", field:"KeepNext"},
                    {name:"Suppress line numbers", id:"suppressLineNumbers", field:"SuppressLineNumbers"}
                ] : []
                delegate: ToolRow {
                    title: modelData.name
                    selected: !!formatPage.format[modelData.field]
                    detail: selected ? "On" : "Off"
                    onClicked: formatPage.edit("setParagraphOption", [modelData.id, !selected])
                }
            }
            SectionTitle { text: "Format painter"; visible: !sheet && !slide }
            ToolRow {
                title: "Copy formatting"
                visible: !sheet && !slide
                detail: details.hasCopiedFormatting ? "Formatting copied" : ""
                onClicked: edit("copyFormatting")
            }
            ToolRow {
                title: "Apply copied formatting"
                visible: !sheet && !slide
                enabled: !!details.hasCopiedFormatting
                onClicked: edit("pasteFormatting")
            }
            SectionTitle { text: "Cells"; visible: workbook }
            ToolRow {
                title: "Cell style"
                visible: workbook
                onClicked: pageStack.push(cellStylesPage)
            }
            ToolRow {
                title: "Horizontal alignment"
                visible: workbook
                onClicked: pick(title, [{label:"Left", value:1}, {label:"Centre", value:2}, {label:"Right", value:0},
                    {label:"Justify", value:3}], undefined, "setAlign")
            }
            ToolRow {
                title: "Vertical alignment"
                visible: workbook
                onClicked: pick(title, [{label:"Top", value:4}, {label:"Middle", value:1}, {label:"Bottom", value:0}],
                    undefined, "setVerticalAlign")
            }
            ToolRow {
                title: "Text orientation"
                visible: workbook
                onClicked: pick(title, [{label:"Horizontal", value:0}, {label:"Tilt up", value:45},
                    {label:"Tilt down", value:-45}, {label:"Rotate up", value:90}, {label:"Rotate down", value:-90},
                    {label:"Stacked letters", value:255}], undefined, "setTextAngle")
            }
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
