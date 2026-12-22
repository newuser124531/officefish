import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: review
    allowedOrientations: Orientation.All
    property string author: ""
    readonly property var changes: (office.document.details || {}).reviewChanges || []
    readonly property var authors: changes.map(function(change) { return change.author }).filter(function(name, index, names) {
        return name && names.indexOf(name) === index
    })
    Component.onCompleted: office.edit("reviewChanges", [])

    SilicaListView {
        anchors.fill: parent
        model: review.changes.filter(function(change) { return !review.author || change.author === review.author })
        header: Column {
            width: parent.width
            PageHeader { title: "Tracked changes" }
            ComboBox {
                width: parent.width
                label: "Author"
                menu: ContextMenu {
                    MenuItem { text: "All authors"; onClicked: review.author = "" }
                    Repeater {
                        model: review.authors
                        MenuItem { text: modelData; onClicked: review.author = modelData }
                    }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                visible: !office.busy && !review.changes.length
                text: "No tracked changes"
            }
        }
        delegate: ToolRow {
            title: modelData.author || "Unknown author"
            detail: Number(modelData.time) > 0 ? Qt.formatDateTime(new Date(Number(modelData.time)), Qt.DefaultLocaleShortDate) : ""
            enabled: !office.busy
            onClicked: {
                var index = modelData.index
                pageStack.pop()
                office.edit("gotoReviewChange", [index])
            }
        }
        VerticalScrollDecorator {}
    }
}
