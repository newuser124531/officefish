import QtQuick 2.6
import Sailfish.Silica 1.0

SilicaFlickable {
    id: tools
    property int slideIndex
    readonly property var slides: office.document.slides || []
    readonly property var slide: slides[slideIndex] || ({})
    readonly property bool ready: !office.busy && slides.length > 0
    signal editSlide(string command, var args)
    signal showSlideList()
    signal showNotes()
    signal pickPicture()
    signal takePicture()
    property var drawConnector
    implicitHeight: rows.height + Theme.paddingLarge
    contentHeight: implicitHeight
    clip: true

    Component { id: previews; StylePreviewPage {} }
    Component { id: picker; ChoicePage {} }
    Component { id: design; SlideDesignPage {} }
    Component { id: transitions; SlideTransitionPage {} }
    Component {
        id: tableSize
        Page {
            allowedOrientations: Orientation.All
            Column {
                width: parent.width
                PageHeader { title: "Slide table" }
                TextField { id: columns; label: "Columns"; text: "3"; width: parent.width; inputMethodHints: Qt.ImhDigitsOnly }
                TextField { id: rowsField; label: "Rows"; text: "3"; width: parent.width; inputMethodHints: Qt.ImhDigitsOnly }
                ToolRow {
                    title: "Choose style"
                    enabled: !office.busy && Number(columns.text) > 0 && Number(rowsField.text) > 0
                        && /^\d+$/.test(columns.text) && /^\d+$/.test(rowsField.text)
                        && Number(columns.text) <= 2147483647 && Number(rowsField.text) <= 2147483647
                    onClicked: {
                        var width = Number(columns.text), height = Number(rowsField.text)
                        pageStack.push(previews, {previewKind:"tableStyles", heading:title, allowDefault:true})
                            .selectedStyle.connect(function(name, style) {
                                pageStack.pop()
                                tools.editSlide("insertTable", [width, height, style])
                            })
                    }
                }
            }
        }
    }
    Component { id: objectTools; ObjectTools { slideIndex: tools.slideIndex; drawConnector: tools.drawConnector } }
    Component {
        id: confirmDelete
        Dialog {
            canAccept: tools.ready && tools.slides.length > 1
            onAccepted: tools.editSlide("deleteSlide", [])
            DialogHeader { title: "Delete this slide?"; acceptText: "Delete" }
        }
    }

    function chooseLayout(adding) {
        pageStack.push(previews, {previewKind:"layouts", heading:adding ? "New slide layout" : "Slide layout"})
            .selectedStyle.connect(function(name, style) {
                tools.editSlide(adding ? "addSlideWithLayout" : "setLayout", [Number(style)])
            })
    }

    Column {
        id: rows
        width: parent.width
        SectionTitle { text: "Slide %1 of %2".arg(tools.slideIndex + 1).arg(tools.slides.length) }
        ToolRow { title: "Browse slides"; onClicked: tools.showSlideList() }
        ToolRow { title: "Speaker notes"; enabled: tools.ready; onClicked: tools.showNotes() }
        ToolRow { title: "Add slide"; enabled: tools.ready; onClicked: tools.editSlide("addSlide", []) }
        ToolRow { title: "Add slide with layout"; enabled: tools.ready; onClicked: tools.chooseLayout(true) }
        ToolRow { title: "Duplicate slide"; enabled: tools.ready; onClicked: tools.editSlide("duplicateSlide", []) }
        ToolRow {
            title: "Move slide earlier"
            enabled: tools.ready && tools.slideIndex > 0
            onClicked: tools.editSlide("moveSlide", [tools.slideIndex - 1])
        }
        ToolRow {
            title: "Move slide later"
            enabled: tools.ready && tools.slideIndex + 1 < tools.slides.length
            onClicked: tools.editSlide("moveSlide", [tools.slideIndex + 1])
        }
        ToolRow {
            title: tools.slide.hidden ? "Show hidden slide" : "Hide slide"
            enabled: tools.ready
            onClicked: tools.editSlide("hideSlide", [!tools.slide.hidden])
        }
        ToolRow { title: "Change layout"; detail: tools.slide.layout || ""; enabled: tools.ready; onClicked: tools.chooseLayout(false) }
        ToolRow {
            title: "Design and background"
            enabled: tools.ready
            onClicked: pageStack.push(design, {editSlide:function(command, args) { tools.editSlide(command, args) }})
        }
        ToolRow {
            title: "Transition"
            enabled: tools.ready
            onClicked: pageStack.push(transitions, {transition:tools.slide.transition || ({}),
                applyTransition:function(settings) { tools.editSlide("setOfficeFishTransition", [settings]) }})
        }
        ToolRow { title: "Insert table"; enabled: tools.ready; onClicked: pageStack.push(tableSize) }
        ToolRow {
            title: "Table actions"
            visible: (office.document.structure || {}).inTable === true
            enabled: tools.ready
            onClicked: pageStack.push(picker, {title:title, choices:[
                {label:"Row above", value:"rowAbove"}, {label:"Row below", value:"rowBelow"},
                {label:"Column to the left", value:"columnLeft"}, {label:"Column to the right", value:"columnRight"},
                {label:"Delete row", value:"deleteRow"}, {label:"Delete column", value:"deleteColumn"},
                {label:"Merge cells", value:"merge"}, {label:"Split cell", value:"split"},
                {label:"Select table", value:"select"}, {label:"Delete table", value:"deleteTable"}
            ], choose:function(action) { office.edit("tableAction", [action]) }})
        }
        ToolRow {
            title: "Table style"
            visible: (office.document.structure || {}).inTable === true
            enabled: tools.ready
            onClicked: pageStack.push(previews, {previewKind:"tableStyles", heading:title})
                .selectedStyle.connect(function(name, style) { office.edit("setTableStyle", [style]) })
        }
        ToolRow {
            title: "Insert symbol"
            enabled: tools.ready && !!office.document.cursor
            onClicked: pageStack.push(picker, {title:title,
                choices:["©","®","™","€","£","¥","±","×","÷","≠","≤","≥","∞","°","µ","Ω","§","¶","•","–","—","…","✓","→","←"],
                choose:function(value) { office.edit("typeText", [value]) }})
        }
        ToolRow { title: "Insert text box"; enabled: tools.ready; onClicked: tools.editSlide("insertTextBox", []) }
        ToolRow { title: "Insert picture"; enabled: tools.ready; onClicked: tools.pickPicture() }
        ToolRow { title: "Take a photo"; enabled: tools.ready; onClicked: tools.takePicture() }
        ToolRow { title: "Shapes and charts"; enabled: tools.ready; onClicked: pageStack.push(objectTools) }
        ToolRow { title: "Delete slide"; enabled: tools.ready && tools.slides.length > 1; onClicked: pageStack.push(confirmDelete) }
    }
    VerticalScrollDecorator {}
}
