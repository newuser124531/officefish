import QtQuick 2.6
import Sailfish.Silica 1.0

Column {
    id: actions
    property bool editing
    property bool ready
    property bool canSave
    property bool source
    property bool pdf
    property bool formatting
    property bool canSelectObjects
    property bool canDelete
    property bool selecting
    property string saveText: qsTranslate("OfficeFish", "Save")
    property var format: ({})
    property bool canUndo
    property bool canRedo

    signal deleteSelection()
    signal edit()
    signal save()
    signal tools()
    signal showFormat()
    signal showComments()
    signal change(string command, bool value)
    signal pickSize()
    signal toggleSelection()
    signal undo()
    signal redo()

    Rectangle {
        width: parent.width
        height: 1
        color: Theme.rgba(Theme.primaryColor, 0.15)
    }

    CompactButton {
        objectName: "editDocument"
        width: parent.width
        height: visible ? Theme.itemSizeSmall : 0
        visible: !actions.editing
        labelSize: Theme.fontSizeMedium
        text: qsTranslate("OfficeFish", "Edit")
        primary: true
        enabled: actions.ready
        onClicked: actions.edit()
    }

    Row {
        id: quick
        width: parent.width
        visible: actions.editing && (!actions.source || actions.canDelete)
        height: visible ? Theme.itemSizeExtraSmall : 0
        readonly property int count: 2 + (actions.canSelectObjects ? 1 : 0) + (actions.formatting ? 4 : 0)
                                     + (actions.canDelete || !actions.source ? 1 : 0)
        readonly property real buttonWidth: (width - (actions.formatting ? sizeButton.width : 0))
            / (count - (actions.formatting ? 1 : 0))

        EditorIconButton {
            objectName: "selectObject"
            width: quick.buttonWidth
            height: quick.height
            visible: actions.canSelectObjects
            glyph: "select"
            Accessible.name: actions.selecting ? "Leave object selection" : "Select objects"
            enabled: actions.ready
            primary: actions.selecting
            onClicked: actions.toggleSelection()
        }
        Repeater {
            model: actions.formatting ? [{label:"B", name:"Bold", command:"setBold"},
                {label:"I", name:"Italic", command:"setItalic"},
                {label:"U", name:"Underline", command:"setUnderline"}] : []
            delegate: CompactButton {
                width: quick.buttonWidth
                height: quick.height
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
            id: sizeButton
            width: visible ? quick.width * 0.23 : 0
            height: quick.height
            visible: actions.formatting
            enabled: actions.ready
            small: true
            text: actions.format.FontSize ? "%1 pt ▾".arg(Math.round(actions.format.FontSize * 10) / 10) : "Size ▾"
            Accessible.name: "Font size"
            onClicked: actions.pickSize()
        }
        EditorIconButton {
            width: quick.buttonWidth
            height: quick.height
            glyph: "undo"
            Accessible.name: "Undo"
            enabled: actions.ready && actions.canUndo
            onClicked: actions.undo()
        }
        EditorIconButton {
            objectName: "deleteEditorSelection"
            width: quick.buttonWidth
            height: quick.height
            glyph: "delete"
            visible: actions.canDelete || !actions.source
            Accessible.name: "Delete selection"
            enabled: actions.ready && actions.canDelete
            onClicked: actions.deleteSelection()
        }
        EditorIconButton {
            width: quick.buttonWidth
            height: quick.height
            glyph: "redo"
            Accessible.name: "Redo"
            enabled: actions.ready && actions.canRedo
            onClicked: actions.redo()
        }
    }

    Row {
        id: command
        width: parent.width
        visible: actions.editing
        height: visible ? Theme.itemSizeSmall : 0

        CompactButton {
            objectName: "openTools"
            width: command.width / 2
            height: parent.height
            text: qsTranslate("OfficeFish", "Tools")
            enabled: actions.ready
            onClicked: actions.tools()
        }
        CompactButton {
            objectName: "openFormat"
            width: command.width / 2
            height: parent.height
            text: actions.source ? actions.saveText : actions.pdf ? "Comments" : qsTranslate("OfficeFish", "Format")
            enabled: actions.source ? actions.canSave : actions.pdf ? actions.ready : actions.ready && actions.formatting
            onClicked: {
                if (actions.source) actions.save()
                else if (actions.pdf) actions.showComments()
                else actions.showFormat()
            }
        }
    }
}
