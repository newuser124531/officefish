import QtQuick 2.6
import Sailfish.Silica 1.0

SilicaFlickable {
    id: tools
    property int slideIndex
    readonly property var slides: office.document.slides || []
    readonly property var slide: slides[slideIndex] || ({})
    readonly property bool ready: !office.busy && slides.length > 0
    signal editSlide(string command, var args)
    signal pickPicture()
    signal takePicture()
    property var drawConnector
    implicitHeight: rows.height + Theme.paddingLarge
    contentHeight: implicitHeight
    clip: true

    Component {
        id: layoutPicker
        Page {
            property bool adding: false
            allowedOrientations: Orientation.All
            SilicaListView {
                anchors.fill: parent
                model: (office.document.details || {}).layouts || []
                header: PageHeader { title: adding ? "New slide layout" : "Slide layout" }
                delegate: ToolRow {
                    title: modelData.name || "Layout %1".arg(index + 1)
                    enabled: !office.busy
                    onClicked: {
                        var command = adding ? "addSlideWithLayout" : "setLayout"
                        var layoutIndex = modelData.index
                        pageStack.pop()
                        tools.editSlide(command, [layoutIndex])
                    }
                }
                VerticalScrollDecorator {}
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
        tools.editSlide("layouts", [])
        pageStack.push(layoutPicker, {adding: adding})
    }

    Column {
        id: rows
        width: parent.width
        SectionTitle { text: "Slide %1 of %2".arg(tools.slideIndex + 1).arg(tools.slides.length) }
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
        ToolRow { title: "Insert text box"; enabled: tools.ready; onClicked: tools.editSlide("insertTextBox", []) }
        ToolRow { title: "Insert picture"; enabled: tools.ready; onClicked: tools.pickPicture() }
        ToolRow { title: "Take a photo"; enabled: tools.ready; onClicked: tools.takePicture() }
        ToolRow { title: "Shapes and charts"; enabled: tools.ready; onClicked: pageStack.push(objectTools) }
        ToolRow { title: "Delete slide"; enabled: tools.ready && tools.slides.length > 1; onClicked: pageStack.push(confirmDelete) }
    }
    VerticalScrollDecorator {}
}
