import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: notes
    allowedOrientations: Orientation.All
    property bool comments: false
    property var openNote
    Component.onCompleted: if (comments) office.edit("comments", [])
    SilicaListView {
        anchors.fill: parent
        model: office.document.notes || []
        header: Column {
            width: parent.width
            PageHeader { title: notes.comments ? "Comments" : "PDF notes" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: (office.document.notes || []).length === 0
                text: notes.comments ? "No comments in this document" : "No notes in this PDF"
                wrapMode: Text.WordWrap
            }
        }
        delegate: ToolRow {
            width: ListView.view.width
            title: modelData.text || "Note"
            detail: (modelData.sheetName ? modelData.sheetName + " · " + modelData.quote
                    : modelData.page >= 0 ? "Page " + (modelData.page + 1) : "")
                    + (modelData.solved ? " · Resolved" : "")
            onClicked: notes.openNote(modelData.id)
        }
        VerticalScrollDecorator {}
    }
}
