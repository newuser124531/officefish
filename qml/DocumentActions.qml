import QtQuick 2.6
import Sailfish.Silica 1.0

Column {
    id: actions
    property bool editing
    property bool ready
    property bool canSave
    property bool source
    property bool pdf
    property bool clipboardPaste
    property bool formatting
    property bool wordRibbon
    property bool ribbonOpen
    property bool hasSelection
    property bool placingNote
    property bool selectionNote
    property string saveText: qsTranslate("OfficeFish", "Save")
    property var format: ({})
    property bool canUndo
    property bool canRedo
    property int issueCount: 0

    signal edit()
    signal pasteText()
    signal copySelection()
    signal cutSelection()
    signal save()
    signal tools()
    signal showFormat()
    signal placeNote()
    signal showNotes()
    signal remark()
    signal diagnostics()
    signal change(string command, bool value)
    signal undo()
    signal redo()

    Rectangle {
        width: parent.width
        height: visible ? 1 : 0
        visible: actions.visible
        color: Theme.rgba(Theme.primaryColor, 0.15)
    }

    Row {
        x: Theme.paddingSmall
        width: parent.width - 2 * x
        visible: !actions.editing
        height: visible ? Theme.itemSizeSmall : 0
        spacing: Theme.paddingSmall

        CompactButton {
            objectName: "editDocument"
            width: parent.width
            height: parent.height
            labelSize: Theme.fontSizeMedium
            text: qsTranslate("OfficeFish", "Edit")
            primary: true
            enabled: actions.ready
            onClicked: actions.edit()
        }
    }

    Row {
        id: quick
        x: Theme.paddingSmall
        width: parent.width - 2 * x
        visible: actions.editing && !actions.source && actions.formatting
        height: visible ? Theme.itemSizeExtraSmall : 0

        Repeater {
            model: actions.pdf ? [] : [{label:"B", name:"Bold", command:"setBold"},
                    {label:"I", name:"Italic", command:"setItalic"},
                    {label:"U", name:"Underline", command:"setUnderline"}]
            delegate: CompactButton {
                width: quick.width * 0.2
                text: modelData.label
                Accessible.name: modelData.name
                primary: !!actions.format[modelData.name]
                bold: index === 0
                italic: index === 1
                underline: index === 2
                enabled: actions.ready
                onClicked: actions.change(modelData.command, !primary)
            }
        }
        CompactButton {
            width: quick.width * (actions.pdf ? 0.5 : 0.2)
            text: "↶"
            Accessible.name: "Undo"
            enabled: actions.ready && actions.canUndo
            onClicked: actions.undo()
        }
        CompactButton {
            width: quick.width * (actions.pdf ? 0.5 : 0.2)
            text: "↷"
            Accessible.name: "Redo"
            enabled: actions.ready && actions.canRedo
            onClicked: actions.redo()
        }
    }

    Row {
        width: parent.width
        visible: actions.editing && actions.wordRibbon && actions.hasSelection
        height: visible ? Theme.itemSizeExtraSmall : 0
        CompactButton { width: parent.width / 2; height: parent.height; text: "Cut"; enabled: actions.ready; onClicked: actions.cutSelection() }
        CompactButton { width: parent.width / 2; height: parent.height; text: "Copy"; enabled: actions.ready; onClicked: actions.copySelection() }
    }

    Row {
        id: command
        x: Theme.paddingSmall
        width: parent.width - 2 * x
        visible: actions.editing
        height: visible ? Theme.itemSizeSmall : 0
        spacing: Theme.paddingSmall
        readonly property int count: actions.pdf
            ? (actions.selectionNote ? 4 : 3) : (actions.formatting ? 3 : 2) + (actions.clipboardPaste ? 1 : 0)
        readonly property real itemWidth: (width - (count - 1) * spacing) / count

        CompactButton {
            objectName: "openTools"
            width: command.itemWidth
            height: parent.height
            text: actions.source ? (actions.issueCount ? "Issues (" + actions.issueCount + ")" : "Diagnostics")
                 : actions.pdf ? "Notes" : actions.wordRibbon ? "Ribbon" : qsTranslate("OfficeFish", "Tools")
            enabled: actions.ready
            primary: actions.ribbonOpen
            onClicked: {
                if (actions.source) actions.diagnostics()
                else if (actions.pdf) actions.showNotes()
                else actions.tools()
            }
        }
        CompactButton {
            objectName: "openFormat"
            width: command.itemWidth
            height: parent.height
            visible: actions.editing && (actions.pdf || actions.formatting)
            text: actions.pdf ? (actions.placingNote ? qsTranslate("OfficeFish", "Cancel") : "Place note") : qsTranslate("OfficeFish", "Format")
            small: actions.pdf && actions.selectionNote
            enabled: actions.ready
            onClicked: actions.pdf ? actions.placeNote() : actions.showFormat()
        }
        CompactButton {
            objectName: "pasteText"
            width: command.itemWidth
            height: parent.height
            visible: actions.clipboardPaste
            text: "Paste"
            enabled: actions.ready && office.clipboardTextAvailable
            onClicked: actions.pasteText()
        }
        CompactButton {
            width: command.itemWidth
            height: parent.height
            visible: actions.editing && actions.pdf && actions.selectionNote
            text: "Mark text"
            small: true
            enabled: actions.ready
            onClicked: actions.remark()
        }
        CompactButton {
            width: command.itemWidth
            height: parent.height
            visible: actions.editing
            objectName: "saveDocument"
            text: actions.saveText
            primary: true
            enabled: actions.canSave
            onClicked: actions.save()
        }
    }
}
