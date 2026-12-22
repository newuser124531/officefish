import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog
    allowedOrientations: Orientation.All
    property string path
    property var preferred: ({})
    property string defaultDelimiter
    property var preview: ({})
    readonly property var options: ({
        imported: true,
        encoding: encoding.currentItem ? encoding.currentItem.value : "",
        delimiter: delimiter.currentItem ? delimiter.currentItem.value : defaultDelimiter,
        decimal: decimal.currentIndex === 1 ? "," : "."
    })
    signal chosen(string path, var options)
    canAccept: raw.checked || (!refreshPreview.running && preview.rows !== undefined)
    onAccepted: chosen(path, raw.checked ? {asText: true, encoding: options.encoding} : options)
    onOptionsChanged: refreshPreview.restart()
    onPathChanged: refreshPreview.restart()
    Component.onCompleted: {
        var codecs = ["", "Windows-1252", "UTF-16LE", "UTF-16BE"]
        var separators = [defaultDelimiter, ",", "\t", ";", "|"]
        encoding.currentIndex = Math.max(0, codecs.indexOf(preferred.encoding || ""))
        delimiter.currentIndex = Math.max(0, separators.indexOf(preferred.delimiter || defaultDelimiter))
        decimal.currentIndex = preferred.decimal === "," ? 1 : 0
    }

    Timer {
        id: refreshPreview
        interval: 80
        onTriggered: if (dialog.path) dialog.preview = office.tablePreview(dialog.path, dialog.options)
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: controls.height
        Column {
            id: controls
            width: parent.width
            DialogHeader { title: "Import table"; acceptText: "Open" }
            ComboBox {
                id: encoding
                width: parent.width
                label: "Encoding"
                menu: ContextMenu {
                    MenuItem { text: "UTF-8 or Unicode BOM"; property string value: "" }
                    MenuItem { text: "Windows-1252"; property string value: "Windows-1252" }
                    MenuItem { text: "UTF-16 little endian"; property string value: "UTF-16LE" }
                    MenuItem { text: "UTF-16 big endian"; property string value: "UTF-16BE" }
                }
            }
            ComboBox {
                id: delimiter
                width: parent.width
                label: "Separator"
                menu: ContextMenu {
                    MenuItem { text: "Suggested"; property string value: dialog.defaultDelimiter }
                    MenuItem { text: "Comma"; property string value: "," }
                    MenuItem { text: "Tab"; property string value: "\t" }
                    MenuItem { text: "Semicolon"; property string value: ";" }
                    MenuItem { text: "Pipe"; property string value: "|" }
                }
            }
            ComboBox {
                id: decimal
                width: parent.width
                label: "Decimal mark"
                menu: ContextMenu {
                    MenuItem { text: "Point" }
                    MenuItem { text: "Comma" }
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: dialog.preview.error ? Theme.errorColor : Theme.secondaryColor
                text: {
                    var p = dialog.preview
                    if (p.error)
                        return p.error
                    if (p.rows === undefined)
                        return "Preparing preview…"
                    var separatorLabel = p.delimiter === "\t" ? "Tab" : p.delimiter
                    return "%1 rows, %2 columns%3 · %4 · Separator %5 · Decimal %6"
                        .arg(p.rows).arg(p.columns).arg(p.sampled ? " in preview" : "")
                        .arg(p.encoding).arg(separatorLabel).arg(p.decimal)
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                color: Theme.secondaryColor
                visible: dialog.preview.sampled === true
                text: "The preview shows complete rows from the start of the file. OfficeFish checks the full table when it opens."
            }
            Repeater {
                model: dialog.preview.preview || []
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    text: Array.prototype.join.call(modelData, "  │  ")
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeSmall
                    elide: Text.ElideRight
                }
            }
            TextSwitch { id: raw; text: "Open as text" }
        }
        VerticalScrollDecorator {}
    }
}
