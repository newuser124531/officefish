import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: notePage
    allowedOrientations: Orientation.All
    property string noteId
    property bool editingDocument
    property bool comment: false
    property var goToComment
    readonly property var note: (office.document.notes || []).filter(function(item) {
        return item.id === notePage.noteId
    })[0]

    Component {
        id: editDialog
        Dialog {
            property bool replying: false
            allowedOrientations: Orientation.All
            canAccept: !office.busy && textInput.text.trim().length > 0
                       && !!notePage.note && (replying || textInput.text.trim() !== notePage.note.text)
            onAccepted: office.edit(replying ? "replyComment" : notePage.comment ? "editComment" : "editNote",
                                    [notePage.noteId, textInput.text.trim()])
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: body.height
                Column {
                    id: body
                    width: parent.width
                    DialogHeader {
                        title: replying ? "Reply to comment" : notePage.comment ? "Edit comment" : "Edit note"
                        acceptText: replying ? "Reply" : "Save"
                    }
                    TextArea {
                        id: textInput
                        width: parent.width
                        label: replying ? "Reply" : notePage.comment ? "Comment" : "Note"
                        text: !replying && notePage.note ? notePage.note.text : ""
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
            onAccepted: office.edit(notePage.comment ? "deleteComment" : "deleteNote", [notePage.noteId])
            DialogHeader { title: notePage.comment ? "Delete comment and replies?" : "Delete note?"; acceptText: "Delete" }
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: body.height + Theme.paddingLarge
        Column {
            id: body
            width: parent.width
            spacing: Theme.paddingSmall
            PageHeader { title: notePage.comment ? "Comment" : "PDF note" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: !notePage.note ? (notePage.comment ? "Comment deleted" : "Note deleted")
                    : notePage.note.solved ? "Resolved" : notePage.note.page >= 0 ? "Page " + (notePage.note.page + 1) : ""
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
                title: notePage.comment ? "Edit comment" : "Edit note"
                visible: notePage.editingDocument && !!notePage.note
                enabled: !office.busy
                onClicked: pageStack.push(editDialog)
            }
            ToolRow {
                title: "Go to comment"
                visible: notePage.comment && !!notePage.note
                enabled: !office.busy
                onClicked: notePage.goToComment(notePage.note)
            }
            ToolRow {
                title: "Reply"
                visible: notePage.comment && notePage.editingDocument && !!notePage.note
                enabled: !office.busy
                onClicked: pageStack.push(editDialog, {replying: true})
            }
            ToolRow {
                title: notePage.note && notePage.note.solved ? "Reopen thread" : "Resolve thread"
                visible: notePage.comment && notePage.editingDocument && !!notePage.note
                enabled: !office.busy
                onClicked: office.edit("resolveComment", [notePage.noteId, !notePage.note.solved])
            }
            ToolRow {
                title: notePage.comment ? "Delete comment" : "Delete note"
                visible: notePage.editingDocument && !!notePage.note
                enabled: !office.busy
                onClicked: pageStack.push(deleteDialog)
            }
            SectionTitle { text: "Replies"; visible: replies.count > 0 }
            Repeater {
                id: replies
                model: notePage.comment && notePage.note ? notePage.note.replies || [] : []
                delegate: Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: (modelData.user ? modelData.user + "\n" : "") + modelData.text
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                }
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
