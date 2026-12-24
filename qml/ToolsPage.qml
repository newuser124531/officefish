import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: tools
    property var revealWorkbookSelection
    Component { id: dataPage; WorkbookDataPage { revealSelection: tools.revealWorkbookSelection } }
    implicitHeight: contents.height + Theme.paddingLarge
    readonly property var doc: office.document
    readonly property bool sheet: doc.kind === "sheet"
    readonly property bool rich: !sheet && doc.format !== "txt"
    readonly property bool workbook: sheet && !doc.delimited
    readonly property var structure: doc.structure || ({})
    readonly property var details: doc.details || ({})
    property Component selectionMenu
    property var chooseFunction
    property var chooseSelection
    property int pageIndex: 0
    property var reviewChanges
    property var pickPicture
    property var takePicture
    property var drawConnector
    property var drawOnDocument
    property var changeReflow
    property var openWatermark
    property var exportDocument
    property var findDocument
    property string ribbonTab: ""
    signal dismiss()

    function inTab(tab) { return !ribbonTab || ribbonTab === tab }

    function edit(command, args) {
        if (!office.busy)
            office.edit(command, args || [])
    }

    function pick(title, choices, command) {
        pageStack.push(choicePage, {title: title, choices: choices,
                           choose: function(value) { edit(command, [value]) }})
    }

    Component { id: choicePage; ChoicePage {} }
    Component {
        id: removeNotesDialog
        Dialog {
            property bool endnotes
            allowedOrientations: Orientation.All
            canAccept: !office.busy
            DialogHeader { title: parent.endnotes ? "Remove all endnotes?" : "Remove all footnotes?"; acceptText: "Remove" }
            onAccepted: tools.edit("removeNotes", [!endnotes, endnotes])
        }
    }
    Component { id: colourPage; ColourPage {} }
    Component { id: searchPage; SearchPage {} }
    Component { id: measurement; MeasurementDialog {} }
    Component { id: pageSetup; PageSetup {} }
    Component { id: drawingStyles; DrawingStylePage {} }
    Component { id: objectTools; ObjectTools { drawConnector: tools.drawConnector } }
    Component {
        id: wordLink
        Dialog {
            id: linkDialog
            readonly property var target: tools.doc.link || ({})
            readonly property bool existing: !!(target.url || target.anchor)
            canAccept: !office.busy && /^(?:https?:\/\/|mailto:|#).+/i.test(address.text.trim())
            onAccepted: tools.edit("setWordLink", [address.text.trim(), caption.text])
            Column {
                width: parent.width
                DialogHeader { title: linkDialog.existing ? "Edit link" : "Insert link"; acceptText: "Save link" }
                TextField {
                    id: address
                    width: parent.width
                    label: "Web, email or #bookmark address"
                    placeholderText: label
                    text: linkDialog.target.url || (linkDialog.target.anchor ? "#" + linkDialog.target.anchor : "")
                    inputMethodHints: Qt.ImhUrlCharactersOnly | Qt.ImhNoAutoUppercase
                    softwareInputPanelEnabled: true
                }
                TextField {
                    id: caption
                    width: parent.width
                    label: "Display text"
                    placeholderText: "Keep current text"
                    softwareInputPanelEnabled: true
                }
            }
        }
    }
    Component {
        id: noteSettingsPage
        Page {
            id: settingsPage
            allowedOrientations: Orientation.All
            property bool endnote: false
            readonly property var settings: tools.details[endnote ? "endnoteSettings" : "footnoteSettings"] || ({})

            function values(labels, names) {
                return labels.map(function(label, index) { return {label:label, value:names[index]} })
            }

            function update(key, value) {
                var next = {pos:settings.pos, format:settings.format, start:settings.start, restart:settings.restart}
                next[key] = value
                tools.edit("setNoteSettings", [endnote, next])
            }

            function pick(title, key, options) {
                pageStack.push(choicePage, {title:title, choices:options, currentValue:settings[key],
                    choose:function(value) { settingsPage.update(key, value) }})
            }

            Component.onCompleted: tools.edit("noteSettings", [endnote])
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: noteOptions.height
                Column {
                    id: noteOptions
                    width: parent.width
                    enabled: !!settingsPage.settings.pos && !office.busy
                    PageHeader { title: settingsPage.endnote ? "Endnote settings" : "Footnote settings" }
                    ToolRow {
                        title: "Position"
                        onClicked: settingsPage.pick(title, "pos", settingsPage.endnote
                            ? settingsPage.values(["End of section", "End of document"], ["sectEnd", "docEnd"])
                            : settingsPage.values(["Bottom of page", "Below text"], ["pageBottom", "beneathText"]))
                    }
                    ToolRow {
                        title: "Number format"
                        onClicked: settingsPage.pick(title, "format", settingsPage.values(
                            ["1, 2, 3", "a, b, c", "A, B, C", "i, ii, iii", "I, II, III"],
                            ["decimal", "lowerLetter", "upperLetter", "lowerRoman", "upperRoman"]))
                    }
                    ToolRow {
                        title: "Start at"
                        detail: String(settingsPage.settings.start || 1)
                        onClicked: {
                            var dialog = pageStack.push(measurement, {title:title, firstLabel:"First number",
                                initialFirst:settingsPage.settings.start || 1, minimum:1, maximum:32767, integers:true})
                            dialog.applied.connect(function(value) { settingsPage.update("start", Math.round(value)) })
                        }
                    }
                    ToolRow {
                        title: "Restart numbering"
                        onClicked: settingsPage.pick(title, "restart", settingsPage.endnote
                            ? settingsPage.values(["Continuous", "Each section"], ["continuous", "eachSect"])
                            : settingsPage.values(["Continuous", "Each section", "Each page"], ["continuous", "eachSect", "eachPage"]))
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }
    Component {
        id: headerFooterLayout
        Dialog {
            id: layout
            readonly property var setup: tools.details.pageSetup || ({})
            property bool populated: false
            function mm(value) { return /^[0-9]+(?:[.,][0-9]+)?$/.test(value) ? Number(value.replace(",", ".")) : NaN }
            function populate() {
                if (!populated && !office.busy && setup.height) {
                    headerDistance.text = String(Math.round(setup.header * 100) / 100)
                    footerDistance.text = String(Math.round(setup.footer * 100) / 100)
                    startNumber.text = setup.pageStart >= 0 ? String(setup.pageStart) : ""
                    populated = true
                }
            }
            allowedOrientations: Orientation.All
            canAccept: populated && !office.busy && mm(headerDistance.text) + mm(footerDistance.text) < setup.height
                && (!startNumber.text || (/^\d+$/.test(startNumber.text) && +startNumber.text <= 32767))
            Component.onCompleted: tools.edit("pageSetupDetails")
            Connections { target: office; onBusyChanged: layout.populate() }
            onAccepted: tools.edit("setHeaderFooterLayout", [mm(headerDistance.text), mm(footerDistance.text),
                startNumber.text ? +startNumber.text : -1])
            Column {
                width: parent.width
                DialogHeader { title: "Header, footer and numbering"; acceptText: "Apply to section" }
                TextField { id: headerDistance; width: parent.width; label: "Header from top (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
                TextField { id: footerDistance; width: parent.width; label: "Footer from bottom (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
                TextField {
                    id: startNumber
                    width: parent.width
                    label: "Start page numbering at"
                    placeholderText: "Continue from previous section"
                    inputMethodHints: Qt.ImhDigitsOnly
                }
            }
        }
    }
    Component {
        id: pageNumberPosition
        ChoicePage {
            title: "Page number position"
            choices: [{label:"Header left", value:[1, 1]}, {label:"Header centre", value:[1, 2]},
                      {label:"Header right", value:[1, 0]}, {label:"Footer left", value:[2, 1]},
                      {label:"Footer centre", value:[2, 2]}, {label:"Footer right", value:[2, 0]}]
            choose: function(position) { tools.edit("insertPageNumber", position) }
        }
    }
    Component {
        id: headerFooterPage
        ChoicePage {
            title: "Headers and footers"
            choices: [{label:"Edit header on this page", value:"header"}, {label:"Edit footer on this page", value:"footer"},
                {label:"Return to the document body", value:"end"}, {label:"Insert page number at the cursor", value:"number"},
                {label:"Insert total page count at the cursor", value:"count"},
                      {label:"Page number position", value:"numberPosition"},
                {label:"Position and page numbering for this section", value:"layout"},
                {label:tools.structure.differentFirst ? "Use the same first page" : "Use a different first page", value:"differentFirst"},
                {label:tools.structure.differentOddEven ? "Use the same odd and even pages" : "Use different odd and even pages",
                    value:"differentOddEven"}]
            choose: function(value) {
                if (value === "header" || value === "footer") {
                    tools.edit("editHeaderFooter", [tools.pageIndex, value === "footer"])
                    tools.dismiss()
                } else if (value === "end") {
                    tools.edit("endHeaderFooter")
                    tools.dismiss()
                } else if (value === "numberPosition") {
                    pageStack.push(pageNumberPosition)
                } else if (value === "number") {
                    tools.edit("insertPageNumber", [-1, 2])
                    tools.dismiss()
                } else if (value === "count") {
                    tools.edit("insertPageCount")
                    tools.dismiss()
                } else if (value === "layout") {
                    pageStack.push(headerFooterLayout)
                } else {
                    tools.edit("setHeaderFooterOption", [value, !tools.structure[value]])
                }
            }
        }
    }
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
            id: table
            property string styleId: ""
            property string styleName: "Document default"
            allowedOrientations: Orientation.All
            // Pass only positive integers that JavaScript can represent exactly.
            function validDimension(text) {
                return /^[1-9][0-9]*$/.test(text) && Number(text) <= 9007199254740991
            }
            canAccept: !office.busy && validDimension(columnCount.text) && validDimension(rowCount.text)
            onAccepted: tools.edit("insertTable", [Number(columnCount.text), Number(rowCount.text), styleId])
            Column {
                width: parent.width
                DialogHeader { title: "Insert table"; acceptText: "Insert" }
                Grid {
                    id: sizes
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    columns: 6
                    Repeater {
                        model: 36
                        delegate: BackgroundItem {
                            readonly property int xCount: index % sizes.columns + 1
                            readonly property int yCount: Math.floor(index / sizes.columns) + 1
                            width: sizes.width / sizes.columns
                            height: Math.min(width, Theme.itemSizeExtraSmall)
                            Accessible.role: Accessible.Button
                            Accessible.name: "%1 columns by %2 rows".arg(xCount).arg(yCount)
                            onClicked: {
                                columnCount.text = String(xCount)
                                rowCount.text = String(yCount)
                            }
                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: Theme.paddingSmall / 3
                                radius: Theme.paddingSmall / 3
                                border.color: Theme.secondaryColor
                                color: xCount <= Number(columnCount.text) && yCount <= Number(rowCount.text)
                                    ? Theme.rgba(Theme.highlightColor, 0.35) : "transparent"
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        preventStealing: true
                        function chooseAt(x, y) {
                            if (x < 0 || y < 0 || x >= width || y >= height)
                                return
                            columnCount.text = String(Math.floor(x * sizes.columns / width) + 1)
                            rowCount.text = String(Math.floor(y * 6 / height) + 1)
                        }
                        onPressed: chooseAt(mouse.x, mouse.y)
                        onPositionChanged: if (pressed) chooseAt(mouse.x, mouse.y)
                    }
                }
                TextField {
                    id: columnCount
                    width: parent.width
                    label: "Columns"
                    text: "2"
                    inputMethodHints: Qt.ImhDigitsOnly
                    softwareInputPanelEnabled: true
                }
                TextField {
                    id: rowCount
                    width: parent.width
                    label: "Rows"
                    text: "2"
                    inputMethodHints: Qt.ImhDigitsOnly
                    softwareInputPanelEnabled: true
                }
                ToolRow {
                    title: "Table style"
                    detail: table.styleName
                    onClicked: {
                        var picker = pageStack.push(stylesPage, {allowDefault:true})
                        picker.selectedStyle.connect(function(name, style) {
                            table.styleId = style
                            table.styleName = name
                        })
                    }
                }
            }
        }
    }
    Component { id: stylesPage; StylePreviewPage {} }
    Component {
        id: sheetName
        Dialog {
            property bool renaming: false
            property bool duplicating: false
            readonly property string entered: nameField.text.trim()
            readonly property bool duplicate: (tools.doc.sheets || []).some(function(item, index) {
                return item.name.toLowerCase() === entered.toLowerCase() && (!renaming || index !== tools.doc.activeSheet)
            })
            allowedOrientations: Orientation.All
            canAccept: !office.busy && entered.length > 0 && entered.length <= 31 && !duplicate
                       && !/[\\/?*:\[\]]/.test(entered) && !/^'|'$/.test(entered)
            onAccepted: tools.edit(renaming ? "renameSheet" : duplicating ? "duplicateSheet" : "addSheet", [entered])
            Column {
                width: parent.width
                DialogHeader {
                    title: renaming ? "Rename sheet" : duplicating ? "Duplicate sheet" : "Add sheet"
                    acceptText: renaming ? "Rename" : duplicating ? "Duplicate" : "Add"
                }
                TextField {
                    id: nameField
                    width: parent.width
                    label: "Sheet name"
                    placeholderText: label
                    text: renaming ? tools.doc.sheetName : duplicating ? tools.doc.sheetName.slice(0, 26) + " copy" : ""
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
            Loader { width: parent.width; sourceComponent: tools.selectionMenu }
            ToolRow {
                title: "Edit selected chart"
                visible: tools.sheet && tools.doc.chart && tools.doc.chart.type !== undefined
                onClicked: pageStack.push(objectTools)
            }
            enabled: !office.busy
            SectionTitle { visible: (tools.inTab("View")); text: "Find and select" }
            ToolRow { visible: (tools.inTab("View")); title: "Find and replace"; onClicked: tools.ribbonTab && tools.findDocument ? tools.findDocument() : pageStack.push(searchPage) }
            ToolRow {
                visible: (tools.inTab("View"))
                title: tools.sheet ? "Select cell range" : "Select text"
                onClicked: {
                    var choose = tools.chooseSelection
                    tools.dismiss()
                    choose()
                }
            }
            SectionTitle { text: "Document"; visible: (tools.inTab("Insert")) && (!tools.sheet)}
            ToolRow {
                title: "Insert picture"
                visible: (tools.inTab("Insert")) && (tools.rich || tools.workbook)
                onClicked: {
                    var pick = tools.pickPicture
                    tools.dismiss()
                    pick()
                }
            }
            ToolRow {
                title: "Take a photo"
                visible: (tools.inTab("Insert")) && (tools.rich || tools.workbook)
                onClicked: {
                    var take = tools.takePicture
                    tools.dismiss()
                    take()
                }
            }
            ToolRow {
                title: "Draw a signature"
                visible: tools.inTab("Insert") && tools.rich && !tools.sheet && !!tools.drawOnDocument
                onClicked: tools.drawOnDocument(true)
            }
            ToolRow {
                title: "Draw freehand"
                visible: tools.inTab("Insert") && tools.rich && !tools.sheet && !!tools.drawOnDocument
                onClicked: tools.drawOnDocument(false)
            }
            ToolRow { title: "Shapes and charts"; visible: (tools.inTab("Insert")) && (tools.rich || tools.workbook); onClicked: pageStack.push(objectTools) }
            ToolRow {
                title: "Word count"
                visible: (tools.inTab("View")) && (!tools.sheet)
                onClicked: pageStack.push(infoPage)
            }
            ToolRow {
                title: "Document outline"
                visible: (tools.inTab("View")) && (tools.rich)
                onClicked: pageStack.push(infoPage, {outline: true})
            }
            ToolRow {
                title: "Insert table"
                visible: (tools.inTab("Insert")) && (tools.rich)
                onClicked: pageStack.push(tableDialog)
            }
            ToolRow {
                title: "Table actions"
                visible: (tools.inTab("Table") || tools.ribbonTab === "Insert") && (tools.rich && !!tools.structure.inTable)
                onClicked: tools.pick(title, [
                    {label:"Insert row above", value:"rowAbove"}, {label:"Insert row below", value:"rowBelow"},
                    {label:"Insert column left", value:"columnLeft"}, {label:"Insert column right", value:"columnRight"},
                    {label:"Delete row", value:"deleteRow"}, {label:"Delete column", value:"deleteColumn"},
                    {label:"Merge cells", value:"merge"}, {label:"Split cell", value:"split"},
                    {label:"Select table", value:"select"}, {label:"Delete table", value:"deleteTable"}
                ], "tableAction")
            }
            ToolRow {
                title: "Table style"
                visible: (tools.inTab("Table") || tools.ribbonTab === "Insert") && (tools.rich && !!tools.structure.inTable)
                onClicked: {
                    var picker = pageStack.push(stylesPage)
                    picker.selectedStyle.connect(function(name, style) { tools.edit("setTableStyle", [style]) })
                }
            }
            ToolRow {
                title: "Insert break"
                visible: (tools.inTab("Insert")) && (tools.rich)
                onClicked: tools.pick(title, [
                    {label:"Line break", value:"line"}, {label:"Page break", value:"page"},
                    {label:"Column break", value:"column"}, {label:"Section break on next page", value:"sectionNextPage"},
                    {label:"Section break on next odd page", value:"sectionOdd"},
                    {label:"Section break on next even page", value:"sectionEven"},
                    {label:"Continuous section break", value:"sectionContinuous"}
                ], "insertBreak")
            }
            ToolRow { title: "Page setup"; visible: (tools.inTab("Layout")) && (tools.rich); onClicked: pageStack.push(pageSetup) }
            ToolRow { title: "Headers and footers"; visible: (tools.inTab("Header") || tools.ribbonTab === "Insert") && (tools.rich); onClicked: pageStack.push(headerFooterPage) }
            ToolRow {
                title: tools.doc.link ? "Edit link" : "Insert link"
                visible: (tools.inTab("Insert")) && (tools.rich)
                onClicked: pageStack.push(wordLink)
            }
            ToolRow { title: "Remove link"; visible: (tools.inTab("Insert")) && (tools.rich && !!tools.doc.link); onClicked: tools.edit("removeWordLink") }
            ToolRow {
                title: "Insert symbol"
                visible: (tools.inTab("Insert")) && (tools.rich)
                onClicked: tools.pick(title, ["©", "®", "™", "€", "£", "¥", "±", "×", "÷", "≠", "≤", "≥",
                    "∞", "°", "µ", "Ω", "§", "¶", "•", "–", "—", "…", "✓", "→", "←"].map(function(symbol) {
                        return {label:symbol, value:symbol}
                    }), "typeText")
            }
            ToolRow {
                title: "Insert or update table of contents"
                visible: (tools.inTab("References")) && (tools.rich)
                onClicked: pageStack.push(choicePage, {title:title, choices:[{label:"Insert", value:"addTableOfContents"},
                    {label:"Update", value:"updateTableOfContents"}], choose:function(command) { tools.edit(command) }})
            }
            ToolRow {
                title: "End columns here"
                visible: (tools.inTab("Layout")) && (tools.rich)
                onClicked: tools.pick(title, [{label:"Balance columns and continue on this page", value:"sectionContinuous"},
                    {label:"Continue on the next page", value:"sectionNextPage"}], "insertBreak")
            }
            ToolRow {
                title: "Footnotes and endnotes"
                visible: (tools.inTab("References")) && (tools.rich)
                onClicked: pageStack.push(choicePage, {title:title, choices:[{label:"Insert footnote", value:"addFootnote"},
                    {label:"Insert endnote", value:"addEndnote"}, {label:"Return to note reference", value:"endNoteEditing"},
                    {label:"Next footnote", value:"nextFootnote"}, {label:"Previous footnote", value:"previousFootnote"},
                    {label:"Next endnote", value:"nextEndnote"}, {label:"Previous endnote", value:"previousEndnote"},
                    {label:"Footnote settings", value:"footnotes"}, {label:"Endnote settings", value:"endnotes"},
                    {label:"Convert all footnotes to endnotes", value:"toEndnotes"},
                    {label:"Convert all endnotes to footnotes", value:"toFootnotes"},
                    {label:"Swap footnotes and endnotes", value:"swap"},
                    {label:"Remove all footnotes", value:"removeFootnotes"},
                    {label:"Remove all endnotes", value:"removeEndnotes"}], choose:function(command) {
                        if (command === "footnotes" || command === "endnotes")
                            pageStack.push(noteSettingsPage, {endnote:command === "endnotes"})
                        else if (command === "toEndnotes" || command === "toFootnotes" || command === "swap")
                            tools.edit("convertNotes", [command])
                        else if (command === "removeFootnotes" || command === "removeEndnotes")
                            pageStack.push(removeNotesDialog, {endnotes: command === "removeEndnotes"})
                        else if (/^(next|previous)/.test(command)) {
                            tools.edit("gotoNote", [/Endnote$/.test(command), /^next/.test(command)])
                            tools.dismiss()
                        } else {
                            tools.edit(command)
                            tools.dismiss()
                        }
                    }})
            }
            ToolRow {
                title: "Style and order object"
                visible: tools.ribbonTab === "Picture"
                onClicked: pageStack.push(drawingStyles)
            }
            SectionTitle { text: "Review"; visible: (tools.inTab("Review")) && (tools.rich)}
            ToolRow {
                title: "Track changes"
                visible: (tools.inTab("Review")) && (tools.rich)
                selected: !!tools.structure.trackChanges
                detail: selected ? "On" : "Off"
                onClicked: tools.edit("setTrackChanges", [!selected])
            }
            ToolRow {
                title: "Review changes"
                visible: (tools.inTab("Review")) && (tools.rich && !!tools.structure.hasChanges)
                onClicked: tools.pick(title, [
                    {label:"Next change", value:"next"}, {label:"Previous change", value:"previous"},
                    {label:"Accept selected change", value:"accept"}, {label:"Reject selected change", value:"reject"}
                ], "reviewAction")
            }
            ToolRow {
                title: "Changes by author"
                visible: (tools.inTab("Review")) && (tools.rich)
                enabled: !!tools.structure.hasChanges && !!tools.reviewChanges
                onClicked: {
                    var open = tools.reviewChanges
                    tools.dismiss()
                    open()
                }
            }
            ToolRow {
                title: "Review display"
                visible: (tools.inTab("Review")) && (tools.rich)
                onClicked: tools.pick(title, [{label:"Markup", value:0}, {label:"Final", value:1},
                    {label:"Original", value:2}], "setReviewMode")
            }
            ToolRow {
                title: "Accept all tracked changes"
                visible: (tools.inTab("Review")) && (tools.rich && !!tools.structure.hasChanges)
                onClicked: pageStack.push(reviewAllDialog)
            }
            ToolRow {
                title: "Reject all tracked changes"
                visible: (tools.inTab("Review")) && (tools.rich && !!tools.structure.hasChanges)
                onClicked: pageStack.push(reviewAllDialog, {acceptingChanges:false})
            }
            ToolRow {
                title: "Mobile view"
                visible: tools.ribbonTab === "View"
                onClicked: tools.changeReflow()
            }
            ToolRow {
                title: "Watermark"
                visible: tools.ribbonTab === "Layout" && !!tools.openWatermark
                onClicked: tools.openWatermark()
            }
            ToolRow {
                title: "Page number position"
                visible: tools.ribbonTab === "Insert" || tools.ribbonTab === "Header"
                onClicked: pageStack.push(pageNumberPosition)
            }
            ToolRow {
                title: "Open link at cursor"
                visible: tools.ribbonTab === "Insert" && !!tools.doc.link
                onClicked: tools.edit("followLink")
            }
            ToolRow {
                title: "Restore original picture size"
                visible: tools.ribbonTab === "Picture"
                onClicked: tools.edit("restorePictureSize")
            }
            ToolRow {
                title: "Wrap text around picture"
                visible: tools.ribbonTab === "Picture"
                onClicked: tools.pick(title, [
                    {label:"In line", value:0}, {label:"Square", value:1},
                    {label:"Tight", value:2}, {label:"Top and bottom", value:4},
                    {label:"Behind text", value:5}, {label:"In front of text", value:6}
                ], "setPictureWrap")
            }
            ToolRow {
                title: "Delete picture"
                visible: tools.ribbonTab === "Picture"
                onClicked: tools.edit("inputKey", [46, false, false])
            }
            ToolRow {
                title: "Export document"
                visible: tools.ribbonTab === "View" && !!tools.exportDocument
                onClicked: tools.exportDocument()
            }
            SectionTitle { text: "Cells"; visible: tools.sheet }
            ToolRow { title: "Copy range"; visible: tools.sheet; onClicked: tools.edit("copyWorksheet") }
            ToolRow {
                title: "Paste range"
                visible: tools.sheet
                enabled: office.clipboardTextAvailable || office.worksheetClipboardAvailable
                onClicked: office.pasteWorksheet("all")
            }
            ToolRow {
                title: "Paste options"
                visible: tools.sheet
                enabled: office.clipboardTextAvailable || office.worksheetClipboardAvailable
                onClicked: {
                    var choices = [{label:"Values", value:"values"}, {label:"Transpose rows and columns", value:"transpose"}]
                    if (office.worksheetClipboardAvailable)
                        choices = choices.concat([{label:"Formulas", value:"formulas"}, {label:"Formats", value:"formats"}])
                    pageStack.push(choicePage, {title:title, choices:choices,
                        choose:function(value) { office.pasteWorksheet(value) }})
                }
            }
            ToolRow {
                title: "Workbook data"
                visible: tools.workbook
                onClicked: pageStack.push(dataPage)
            }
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
                onClicked: pageStack.push(choicePage, {title:title, choices:[
                    {label:"Insert row above", value:[false, false]}, {label:"Insert row below", value:[false, true]},
                    {label:"Insert column left", value:[true, false]}, {label:"Insert column right", value:[true, true]}
                ], choose:function(value) { tools.edit("insertSheetSide", value) }})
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
                title: "Fit row height to content"
                visible: tools.workbook
                onClicked: tools.edit("autoFitRows")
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
            ToolRow { title: "Duplicate sheet"; visible: tools.workbook; onClicked: pageStack.push(sheetName, {duplicating:true}) }
            ToolRow {
                title: "Move sheet"
                visible: tools.workbook
                enabled: (tools.doc.sheets || []).length > 1
                onClicked: {
                    var positions = (tools.doc.sheets || []).map(function(sheet, index) {
                        return {label:"Before %1".arg(sheet.name), value:index}
                    }).filter(function(entry) { return entry.value !== tools.doc.activeSheet && entry.value !== tools.doc.activeSheet + 1 })
                    if (tools.doc.activeSheet < tools.doc.sheets.length - 1)
                        positions.push({label:"Move to the end", value:tools.doc.sheets.length})
                    tools.pick(title, positions, "moveSheet")
                }
            }
            ToolRow {
                title: "Tab colour"
                visible: tools.workbook
                onClicked: {
                    var active = (tools.doc.sheets || [])[tools.doc.activeSheet] || ({})
                    pageStack.push(colourPage, {title:title, currentValue:active.tabColour || "", resetText:"Default tab colour",
                        choose:function(value) { tools.edit("setSheetTabColour", [value]) }})
                }
            }
            ToolRow {
                title: "Hide current sheet"
                visible: tools.workbook
                enabled: (tools.doc.sheets || []).filter(function(item) { return !item.hidden }).length > 1
                onClicked: tools.edit("hideSheet")
            }
            ToolRow {
                title: "Show a hidden sheet"
                visible: tools.workbook && (tools.doc.sheets || []).some(function(item) { return item.hidden })
                onClicked: tools.pick(title, tools.doc.sheets.map(function(sheet, index) {
                    return {label:sheet.name, value:index, hidden:sheet.hidden}
                }).filter(function(entry) { return entry.hidden }), "showSheet")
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
