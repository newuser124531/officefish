import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string family: "text"
    readonly property var formats: office.newFormats()
    readonly property var types: formats.filter(function(item) { return item.family === page.family })
    readonly property var selectedType: types[type.currentIndex]
    property string folder: office.defaultFolder()
    property string message
    property string pendingName
    property string pendingFormat
    property bool replaceWhenActive: false
    signal created(string path, var options)

    function selectFamily(value) {
        if (family !== value) {
            family = value
            type.currentIndex = 0
        }
    }

    function create(replace) {
        message = ""
        office.createFile(folder, pendingName, pendingFormat, replace)
    }

    Connections {
        target: office
        onNotice: if (page.status === PageStatus.Active && error) page.message = message
        onFileSaved: if (page.pendingName && page.status === PageStatus.Active) {
            var custom = page.pendingFormat === "custom"
            page.pendingName = ""
            page.created(path, custom ? {asText: true} : {imported: true})
            pageStack.pop()
        }
    }

    Component {
        id: folders
        FolderPage { onSelected: page.folder = path }
    }
    Component {
        id: confirm
        Dialog {
            onAccepted: { page.replaceWhenActive = true; replacement.restart() }
            Column {
                width: parent.width
                DialogHeader { title: "Replace existing file?"; acceptText: "Replace" }
                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    text: page.pendingName + " already exists in this folder."
                }
            }
        }
    }
    onStatusChanged: if (status === PageStatus.Active && replaceWhenActive) replacement.restart()
    Timer {
        id: replacement
        interval: 0
        onTriggered: if (page.status === PageStatus.Active && page.replaceWhenActive) {
            page.replaceWhenActive = false
            page.create(true)
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            PageHeader { title: "Create document" }
            Row {
                width: parent.width - 2 * Theme.horizontalPageMargin
                x: Theme.horizontalPageMargin
                Repeater {
                    model: [{id: "text", label: "Text document"}, {id: "spreadsheet", label: "Spreadsheet"},
                        {id: "presentation", label: "Presentation"}]
                    delegate: CompactButton {
                        objectName: modelData.id + "DocumentKind"
                        width: parent.width / 3
                        height: Theme.itemSizeSmall
                        small: true
                        text: modelData.label
                        primary: page.family === modelData.id
                        Accessible.checkable: true
                        Accessible.checked: primary
                        onClicked: page.selectFamily(modelData.id)
                    }
                }
            }
            ComboBox {
                id: type
                objectName: "createFormat"
                width: parent.width
                label: "Format"
                currentIndex: 0
                menu: ContextMenu {
                    Repeater {
                        model: page.types
                        MenuItem { text: modelData.label }
                    }
                }
            }
            TextField {
                id: filename
                width: parent.width
                label: "Filename"
                placeholderText: page.selectedType && page.selectedType.id === "custom" ? "For example, analysis.py" : "Untitled"
                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            }
            ToolRow { title: "Folder"; detail: page.folder; onClicked: pageStack.push(folders, {folder: page.folder}) }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Create"
                enabled: !!page.selectedType && filename.text.trim().length > 0 && !office.busy
                onClicked: {
                    var selected = page.selectedType
                    var name = filename.text.trim()
                    var suffix = selected.suffix
                    var suffixAccepted = Array.prototype.some.call(selected.extensions || [], function(extension) {
                        return name.toLowerCase().slice(-extension.length - 1) === "." + extension
                    })
                    if (suffix && !suffixAccepted)
                        name += "." + suffix
                    page.pendingName = name
                    page.pendingFormat = selected.id
                    if (office.fileExists(page.folder, name))
                        pageStack.push(confirm)
                    else
                        page.create(false)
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
