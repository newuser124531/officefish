import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    signal selected(var item)
    readonly property var outline: (office.document.details || {}).pdfOutline || []
    Component.onCompleted: office.edit("pdfOutline", [])
    SilicaListView {
        anchors.fill: parent
        model: page.outline
        header: Column {
            width: parent.width
            PageHeader { title: "Document outline" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                visible: !office.busy && !page.outline.length
                text: "This document has no outline entries"
                wrapMode: Text.Wrap
            }
        }
        delegate: ToolRow {
            title: Array(Math.max(1, Math.min(7, modelData.level))).join("  ") + (modelData.title || "Untitled entry")
            detail: "Page %1".arg(modelData.page + 1)
            onClicked: {
                var target = modelData
                pageStack.pop()
                page.selected(target)
            }
        }
        VerticalScrollDecorator {}
    }
}
