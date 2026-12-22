import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: notePage
    allowedOrientations: Orientation.All
    property string noteId
    property bool editingDocument
    readonly property var note: (office.document.notes || []).filter(function(item) {
        return item.id === notePage.noteId
    })[0]

    Component {
        id: editDialog
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy && textInput.text.trim().length > 0
                       && !!notePage.note && textInput.text.trim() !== notePage.note.text
            onAccepted: office.edit("editNote", [notePage.noteId, textInput.text.trim()])
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: body.height
                Column {
                    id: body
                    width: parent.width
                    DialogHeader { title: "Edit note"; acceptText: "Save note" }
                    TextArea {
                        id: textInput
                        width: parent.width
                        label: "Note"
                        text: notePage.note ? notePage.note.text : ""
                        wrapMode: TextEdit.Wrap
                        softwareInputPanelEnabled: true
                    }
                }
            }
        }
    }

    Component {
        id: deleteDialog
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy && !!notePage.note
            onAccepted: office.edit("deleteNote", [notePage.noteId])
            DialogHeader { title: "Delete note?"; acceptText: "Delete" }
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: body.height + Theme.paddingLarge
        Column {
            id: body
            width: parent.width
            spacing: Theme.paddingSmall
            PageHeader { title: "PDF note" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: notePage.note ? "Page " + (notePage.note.page + 1) : "Note deleted"
                color: Theme.secondaryColor
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !!notePage.note && !!notePage.note.quote
                text: visible ? notePage.note.quote : ""
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                color: Theme.secondaryColor
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: notePage.note ? notePage.note.text : ""
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
            }
            ToolRow {
                title: "Edit note"
                visible: notePage.editingDocument && !!notePage.note
                enabled: !office.busy
                onClicked: pageStack.push(editDialog)
            }
            ToolRow {
                title: "Delete note"
                visible: notePage.editingDocument && !!notePage.note
                enabled: !office.busy
                onClicked: pageStack.push(deleteDialog)
            }
            Label {
                id: failure
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: text.length > 0
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                color: Theme.errorColor
            }
        }
        VerticalScrollDecorator {}
    }
    Connections {
        target: office
        onBusyChanged: if (office.busy) failure.text = ""
        onNotice: if (error) failure.text = message
    }
}
