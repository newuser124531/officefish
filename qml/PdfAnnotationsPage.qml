import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: inspector
    allowedOrientations: Orientation.All
    property bool editing
    readonly property var annotations: (office.document.details || {}).pdfAnnotations || []
    signal jump(var annotation)
    Component.onCompleted: office.edit("pdfAnnotations", [])

    SilicaListView {
        anchors.fill: parent
        model: inspector.annotations
        header: Column {
            width: parent.width
            PageHeader { title: "PDF annotations" }
            Label {
                x: Theme.horizontalPageMargin
                visible: !office.busy && !inspector.annotations.length
                text: "No annotations"
            }
        }
        delegate: ListItem {
            id: item
            width: ListView.view.width
            readonly property var annotation: modelData
            contentHeight: Theme.itemSizeSmall
            enabled: !office.busy
            onClicked: inspector.jump(item.annotation)
            menu: ContextMenu {
                MenuItem {
                    text: "Delete annotation"
                    visible: inspector.editing && !item.annotation.locked
                    onClicked: {
                        var id = item.annotation.id
                        item.remorseAction("Deleting annotation", function() {
                            if (!office.busy)
                                office.edit("pdfAnnotationAction", [id, "delete"])
                        })
                    }
                }
            }
            Label {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                text: (item.annotation.text || item.annotation.type) + " · Page " + (item.annotation.page + 1)
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
        }
        VerticalScrollDecorator {}
    }
}
