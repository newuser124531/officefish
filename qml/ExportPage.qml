import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string folder
    property string basename
    property bool paginated
    property int currentPage
    property int pageCount
    property var draft
    property var formats: office.exportFormats()
    readonly property string format: formats[type.currentIndex] ? formats[type.currentIndex].id : "pdf"
    readonly property bool range: format === "pdf" && paginated && selectedPages.checked
    readonly property bool validRange: !range || (start.acceptableInput && end.acceptableInput
                                                   && Number(start.text) <= Number(end.text))
    property string message
    property bool shareResult
    signal exported(string path, bool share)

    Connections {
        target: office
        onNotice: if (page.status === PageStatus.Active && error) page.message = message
        onFileExported: if (page.status === PageStatus.Active) {
            page.exported(path, page.shareResult)
            pageStack.pop()
        }
    }

    Component {
        id: folders
        FolderPage { onSelected: page.folder = path }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            PageHeader { title: "Export" }
            ComboBox {
                id: type
                width: parent.width
                label: "Format"
                menu: ContextMenu {
                    Repeater {
                        model: page.formats
                        MenuItem { text: modelData.label }
                    }
                }
            }
            TextField {
                id: filename
                width: parent.width
                label: "Filename"
                text: page.basename + "." + page.format
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            }
            ToolRow { title: "Folder"; detail: page.folder; onClicked: pageStack.push(folders, {folder: page.folder}) }
            TextSwitch {
                id: selectedPages
                visible: page.format === "pdf" && page.paginated
                text: "Selected pages"
                description: "Exports a visual copy without searchable text or interactive links"
            }
            Row {
                width: parent.width
                visible: page.range
                TextField {
                    id: start
                    width: parent.width / 2
                    label: "First page"
                    text: String(page.currentPage + 1)
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: IntValidator { bottom: 1; top: Math.max(1, page.pageCount) }
                }
                TextField {
                    id: end
                    width: parent.width / 2
                    label: "Last page"
                    text: String(page.currentPage + 1)
                    inputMethodHints: Qt.ImhDigitsOnly
                    validator: IntValidator { bottom: 1; top: Math.max(1, page.pageCount) }
                }
            }
            TextSwitch { id: share; text: "Share after export" }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Export"
                enabled: !office.busy && filename.text.trim().length > 0 && page.validRange
                onClicked: {
                    page.message = ""
                    page.shareResult = share.checked
                    office.exportFile(page.folder, filename.text.trim(), page.format,
                        page.format === "png" ? page.currentPage : page.range ? Number(start.text) - 1 : -1,
                        page.format === "png" ? page.currentPage : page.range ? Number(end.text) - 1 : -1, page.draft)
                }
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
                color: Theme.errorColor
                visible: !!page.message
                text: page.message
            }
        }
        VerticalScrollDecorator {}
    }
}
