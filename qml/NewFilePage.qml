import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string family: "text"
    readonly property var formats: office.newFormats()
    readonly property var types: formats.filter(function(item) { return item.family === page.family })
    readonly property var selectedType: templateType || types[type.currentIndex]
    property var templateType: null
    property string templatePath
    property string folder: office.defaultFolder()
    property string message
    property string pendingName
    property string pendingFormat
    property bool replaceWhenActive: false
    property bool creating: false
    backNavigation: !creating
    signal created(string path, var options)

    function selectFamily(value) {
        if (family !== value) {
            family = value
            type.currentIndex = 0
        }
    }

    function create(replace) {
        if (office.busy)
            return
        message = ""
        creating = true
        office.createFile(folder, pendingName, pendingFormat, replace, templatePath)
    }

    Connections {
        target: office
        onNotice: if (page.creating && error) {
            page.creating = false
            page.message = message
        }
        onFileCreated: if (page.creating) {
            var custom = page.pendingFormat === "custom"
            page.creating = false
            page.created(path, {asText: custom, imported: true, editOnOpen: true})
            pageStack.pop()
        }
    }

    Component {
        id: folders
        FolderPage { onSelected: page.folder = path }
    }
    Component {
        id: templates
        FilePickerPage {
            title: "Choose a template document"
            onSelectedContentPropertiesChanged: {
                var picked = selectedContentProperties ? selectedContentProperties.filePath : ""
                if (!picked)
                    return
                var detected = office.describeFile(picked)
                var choice = page.formats.filter(function(item) { return item.id === detected.id })[0]
                if (!detected.template || !choice) {
                    page.message = "Choose a DOCX, ODT, XLSX, ODS, PPTX or ODP document."
                    return
                }
                page.templatePath = picked
                page.templateType = choice
                page.message = ""
            }
        }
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
            enabled: !page.creating
            PageHeader { title: qsTranslate("OfficeFish", "Create document") }
            ToolRow {
                title: "Start from an existing document"
                detail: page.templatePath.split("/").pop()
                onClicked: pageStack.push(templates)
            }
            ToolRow {
                title: "Start with a blank document"
                visible: !!page.templateType
                onClicked: {
                    page.templatePath = ""
                    page.templateType = null
                    page.message = ""
                }
            }
            Row {
                visible: !page.templateType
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
                label: qsTranslate("OfficeFish", "Format")
                visible: !page.templateType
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
                enabled: !!page.selectedType && !office.busy
                         && (page.selectedType.id !== "custom" || filename.text.trim().length > 0)
                onClicked: {
                    var selected = page.selectedType
                    var name = filename.text.trim() || "Untitled"
                    var suffix = selected.suffix
                    var suffixAccepted = Array.prototype.some.call(selected.extensions || [], function(extension) {
                        return name.toLowerCase().slice(-extension.length - 1) === "." + extension
                    })
                    if (suffix && !suffixAccepted)
                        name += "." + suffix
                    page.pendingName = name
                    page.pendingFormat = selected.id
                    if (office.fileExists(page.folder, name)) {
                        if (page.templateType)
                            page.message = "Choose a new filename for the document."
                        else
                            pageStack.push(confirm)
                    } else {
                        page.create(false)
                    }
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
