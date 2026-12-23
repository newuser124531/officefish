import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog
    allowedOrientations: Orientation.All
    property string path
    readonly property string codec: encoding.currentItem ? encoding.currentItem.value : ""
    readonly property var preview: path ? office.textPreview(path, codec) : ({})
    signal chosen(string path, var options)
    canAccept: preview.text !== undefined
    onAccepted: chosen(path, {asText: true, encoding: codec})

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: controls.height
        Column {
            id: controls
            width: parent.width
            DialogHeader { title: "Open as text"; acceptText: "Open" }
            ComboBox {
                id: encoding
                width: parent.width
                label: "Encoding"
                menu: ContextMenu {
                    MenuItem { text: "UTF-8 or Unicode BOM"; property string value: "" }
                    MenuItem { text: "UTF-8"; property string value: "UTF-8" }
                    MenuItem { text: "UTF-16 little endian"; property string value: "UTF-16LE" }
                    MenuItem { text: "UTF-16 big endian"; property string value: "UTF-16BE" }
                    MenuItem { text: "Windows-1252"; property string value: "Windows-1252" }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: dialog.preview.error ? Theme.errorColor : Theme.secondaryColor
                text: dialog.preview.error || (dialog.preview.encoding || "") + (dialog.preview.sampled ? " · Sample" : "")
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                font.family: "monospace"
                text: dialog.preview.text || ""
            }
        }
        VerticalScrollDecorator {}
    }
}
