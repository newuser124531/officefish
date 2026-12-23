import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string message: ""
    signal restore(string path, var options)

    Connections {
        target: office
        onNotice: if (page.status === PageStatus.Active) page.message = message
    }

    Component {
        id: destination
        FolderPage {}
    }

    Component {
        id: draftDetails
        Page {
            id: details
            property var draft
            property string folder: office.defaultFolder()
            property string message: ""
            allowedOrientations: Orientation.All
            Connections {
                target: office
                onNotice: if (details.status === PageStatus.Active) details.message = message
                onRecoveryFilesChanged: if (!details.exists && details.status === PageStatus.Active) leave.restart()
            }
            readonly property bool exists: !!draft && office.recoveryFiles.some(function(item) { return item.id === draft.id })
            onStatusChanged: if (status === PageStatus.Active && !exists) leave.restart()
            Timer { id: leave; interval: 0; onTriggered: if (!details.exists && details.status === PageStatus.Active) pageStack.pop() }
            Component {
                id: copyName
                Dialog {
                    id: copyDialog
                    property string folder: details.folder
                    canAccept: !office.busy && nameField.text.trim().length > 0
                    onAccepted: {
                        var name = nameField.text.trim()
                        var suffix = "." + details.draft.format
                        if (name.toLowerCase().slice(-suffix.length) !== suffix)
                            name += suffix
                        office.copyRecovery(details.draft.id, folder, name)
                    }
                    Column {
                        width: parent.width
                        DialogHeader { title: "Save recovered copy"; acceptText: "Save copy" }
                        TextField {
                            id: nameField
                            width: parent.width
                            label: "Filename"
                            text: details.draft.name.replace(/\.[^.]+$/, "") + "-recovered." + details.draft.format
                            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        }
                        ToolRow {
                            title: "Folder"
                            detail: copyDialog.folder
                            onClicked: {
                                var picker = pageStack.push(destination, {folder: copyDialog.folder})
                                picker.selected.connect(function(path) { copyDialog.folder = path })
                            }
                        }
                    }
                }
            }
            Component {
                id: discardDialog
                Dialog {
                    onAccepted: office.discardRecovery(details.draft.id)
                    DialogHeader { title: "Discard recovery draft?"; acceptText: "Discard" }
                }
            }
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: controls.height + Theme.paddingLarge
                Column {
                    id: controls
                    width: parent.width
                    PageHeader { title: details.draft.name }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        text: details.draft.original
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: Theme.secondaryColor
                    }
                    ToolRow {
                        title: "Restore unsaved changes"
                        enabled: !office.busy
                        onClicked: page.restore(details.draft.original, {recoveryId: details.draft.id, imported: true})
                    }
                    ToolRow { title: "Save a copy"; enabled: !office.busy; onClicked: pageStack.push(copyName) }
                    ToolRow { title: "Discard draft"; enabled: !office.busy; onClicked: pageStack.push(discardDialog) }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        text: details.message
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }

    SilicaListView {
        anchors.fill: parent
        model: office.recoveryFiles
        header: Column {
            width: parent.width
            PageHeader { title: "Recovery drafts" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: page.message || (office.recoveryFiles.length ? "" : "No unsaved drafts")
                visible: !!text
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
        }
        delegate: ToolRow {
            width: ListView.view.width
            title: modelData.name
            detail: Qt.formatDateTime(new Date(modelData.updated), Qt.DefaultLocaleShortDate)
            onClicked: pageStack.push(draftDetails, {draft: modelData})
        }
        VerticalScrollDecorator {}
    }
}
