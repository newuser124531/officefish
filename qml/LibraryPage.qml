import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0

Page {
    id: home
    property bool openNoticeDismissed: false
    allowedOrientations: Orientation.All
    signal documentChosen(string path, var options)

    Component {
        id: picker
        FilePickerPage {
            property bool asText: false
            title: asText ? "Choose text file" : qsTranslate("OfficeFish", "Open file")
            onSelectedContentPropertiesChanged: {
                var path = selectedContentProperties ? selectedContentProperties.filePath : ""
                if (path)
                    home.documentChosen(path, asText ? {askText: true} : {})
            }
        }
    }

    Component {
        id: newFile
        NewFilePage { onCreated: home.documentChosen(path, options) }
    }

    Component {
        id: recovery
        RecoveryPage {
            onRestore: {
                pageStack.pop(home)
                home.documentChosen(path, options)
            }
        }
    }

    Component {
        id: examples
        Page {
            allowedOrientations: Orientation.All
            SilicaListView {
                anchors.fill: parent
                model: office.examples()
                header: PageHeader { title: qsTranslate("OfficeFish", "Example documents") }
                delegate: ToolRow {
                    width: ListView.view.width
                    title: modelData.title
                    detail: modelData.name
                    onClicked: {
                        var path = modelData.path
                        pageStack.pop()
                        home.documentChosen(path, {example: true, readOnly: true})
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }

    Component {
        id: aboutPage
        Page {
            allowedOrientations: Orientation.All
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: aboutColumn.height
                Column {
                    id: aboutColumn
                    width: parent.width
                    spacing: Theme.paddingMedium
                    PageHeader { title: "About OfficeFish" }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: "OfficeFish %1\nCopyright © 2026 OfficeFish contributors."
                              .arg(Qt.application.version)
                    }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: "OfficeFish provides native, offline editing on Sailfish OS using Euro-Office, which is based on ONLYOFFICE by Ascensio System SIA."
                    }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        wrapMode: Text.WordWrap
                        textFormat: Text.PlainText
                        text: "You may redistribute OfficeFish under the GNU AGPL v3. It comes without warranty. Bundled components retain their own copyright and licence notices."
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Licence and credits"
                        onClicked: pageStack.push(licencesPage)
                    }
                    Button {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Source for this release"
                        onClicked: Qt.openUrlExternally("https://github.com/newuser124531/officefish/releases/tag/v"
                                                      + Qt.application.version)
                    }
                }
            }
        }
    }

    Component { id: languages; LanguagePage {} }
    Component { id: licencesPage; LicencesPage {} }

    Column {
        anchors.top: parent.top
        anchors.topMargin: !home.isLandscape && Screen.hasCutouts ? Screen.topCutout.height : 0
        id: libraryHeader
        width: home.width
        PageHeader { title: "OfficeFish" }
        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            visible: !!office.interruptedOpen && !home.openNoticeDismissed
            text: visible ? "OfficeFish stopped while opening %1.".arg(office.interruptedOpen) : ""
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: Theme.highlightColor
            font.pixelSize: Theme.fontSizeSmall
        }
        ToolRow {
            title: "Dismiss"
            visible: !!office.interruptedOpen && !home.openNoticeDismissed
            onClicked: home.openNoticeDismissed = true
        }
        Row {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            spacing: Theme.paddingSmall
            CompactButton {
                width: (parent.width - parent.spacing) / 2
                height: Theme.itemSizeMedium
                labelSize: Theme.fontSizeSmall
                primary: true
                text: qsTranslate("OfficeFish", "Open file")
                enabled: !office.busy
                onClicked: pageStack.push(picker)
            }
            CompactButton {
                width: (parent.width - parent.spacing) / 2
                height: Theme.itemSizeMedium
                labelSize: Theme.fontSizeSmall
                text: qsTranslate("OfficeFish", "Create document")
                enabled: !office.busy
                onClicked: pageStack.push(newFile)
            }
        }
        ToolRow {
            visible: office.recoveryFiles.length > 0
            title: qsTranslate("OfficeFish", "Recovery drafts")
            detail: String(office.recoveryFiles.length)
            onClicked: pageStack.push(recovery)
        }
        Item { width: parent.width; height: Theme.paddingMedium }
        SectionTitle { text: qsTranslate("OfficeFish", "Recent files"); visible: launcher.count > 0 }
    }

    SilicaListView {
        id: launcher
        objectName: "recentFiles"
        anchors.top: libraryHeader.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        model: office.recentFiles
        PullDownMenu {
            MenuItem {
                text: "Clear recent files"
                visible: launcher.count > 0
                onClicked: office.clearRecentFiles()
            }
            MenuItem { text: qsTranslate("OfficeFish", "Open as text"); onClicked: pageStack.push(picker, {asText: true}) }
            MenuItem { text: qsTranslate("OfficeFish", "Example documents"); onClicked: pageStack.push(examples) }
            MenuItem { text: qsTranslate("OfficeFish", "Recovery drafts"); onClicked: pageStack.push(recovery) }
            MenuItem {
                text: qsTranslate("OfficeFish", "Language")
                visible: typeof officeLanguage !== "undefined"
                onClicked: pageStack.push(languages)
            }
            MenuItem { text: qsTranslate("OfficeFish", "About"); onClicked: pageStack.push(aboutPage) }
        }
        delegate: BackgroundItem {
            width: launcher.width
            height: Theme.itemSizeMedium
            enabled: !office.busy
            Accessible.name: modelData.name
            Accessible.role: Accessible.Button
            onClicked: home.documentChosen(modelData.path, {})

            Rectangle {
                id: formatBadge
                readonly property string extension: modelData.name.lastIndexOf(".") > 0
                    ? modelData.name.slice(modelData.name.lastIndexOf(".") + 1).slice(0, 7).toUpperCase() : ""
                x: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(Theme.itemSizeExtraSmall, badgeText.implicitWidth + 2 * Theme.paddingSmall)
                height: Theme.itemSizeExtraSmall * 0.67
                radius: Theme.paddingSmall
                color: Theme.rgba(Theme.highlightBackgroundColor, 0.25)
                visible: !!extension
                Label {
                    id: badgeText
                    anchors.centerIn: parent
                    text: formatBadge.extension
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.highlightColor
                }
            }

            Column {
                anchors.left: formatBadge.visible ? formatBadge.right : parent.left
                anchors.right: parent.right
                anchors.leftMargin: formatBadge.visible ? Theme.paddingMedium : Theme.horizontalPageMargin
                anchors.rightMargin: removeRecent.width + Theme.paddingSmall
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.paddingSmall / 2
                Label {
                    width: parent.width
                    text: modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideMiddle
                }
                Label {
                    width: parent.width
                    text: modelData.missing ? "File not found"
                        : modelData.opened ? Format.formatDate(modelData.opened, Formatter.TimepointRelative) : modelData.folder
                    textFormat: Text.PlainText
                    font.pixelSize: Theme.fontSizeExtraSmall
                    color: Theme.secondaryColor
                    elide: Text.ElideLeft
                }
            }
            IconButton {
                id: removeRecent
                width: Theme.itemSizeExtraSmall
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                icon.source: "image://theme/icon-m-clear"
                Accessible.name: "Remove %1 from recent files".arg(modelData.name)
                onClicked: office.removeRecentFile(modelData.path)
            }
        }
        VerticalScrollDecorator {}
    }

}
