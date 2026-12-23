import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    readonly property var watermark: (office.document.details || {}).watermark
    property bool loaded: false
    Component.onCompleted: office.edit("wordWatermark", [])
    Connections {
        target: office
        onOperationCompleted: if (!page.loaded && !error && page.watermark) {
            labelField.text = page.watermark.text || ""
            page.loaded = true
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            PageHeader { title: "Text watermark" }
            TextField {
                id: labelField
                width: parent.width
                label: "Watermark text"
                placeholderText: "For example, Draft"
            }
            ToolRow {
                title: "Apply text watermark"
                enabled: page.loaded && !office.busy && labelField.text.trim().length > 0
                onClicked: {
                    Qt.inputMethod.commit()
                    office.edit("setWordWatermark", [labelField.text])
                    pageStack.pop()
                }
            }
            ToolRow {
                title: "Remove watermark"
                visible: !!page.watermark && !!page.watermark.present
                enabled: !office.busy
                onClicked: {
                    office.edit("setWordWatermark", [""])
                    pageStack.pop()
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
