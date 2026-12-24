import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string message: ""
    property var selectedIds: []
    readonly property bool selecting: selectedIds.length > 0

    function toggleDraft(id) {
        var selection = selectedIds.slice()
        var index = selection.indexOf(id)
        if (index === -1)
            selection.push(id)
        else
            selection.splice(index, 1)
        selectedIds = selection
    }
    signal restore(string path, var options)

    Connections {
        target: office
        onNotice: if (page.status === PageStatus.Active) page.message = message
        onRecoveryFilesChanged: {
            var ids = office.recoveryFiles.map(function(draft) { return draft.id })
            page.selectedIds = page.selectedIds.filter(function(id) { return ids.indexOf(id) !== -1 })
        }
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

    Component {
        id: discardSelected
        Dialog {
            id: confirmation
            property var ids: []
            canAccept: ids.length > 0 && !office.busy
            DialogHeader {
                title: confirmation.ids.length === 1 ? "Discard recovery draft?"
                    : "Discard %1 recovery drafts?".arg(confirmation.ids.length)
                acceptText: "Discard"
            }
            onAccepted: office.discardRecoveryDrafts(ids)
        }
    }

    SilicaListView {
        anchors.top: parent.top
        anchors.bottom: selectionActions.top
        width: parent.width
        model: office.recoveryFiles
        header: Column {
            width: parent.width
            PageHeader { title: page.selecting ? "%1 selected".arg(page.selectedIds.length) : "Recovery drafts" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: page.message || (office.recoveryFiles.length
                    ? "Press and hold a draft to select it." : "No unsaved drafts")
                visible: !!text
                wrapMode: Text.Wrap
                textFormat: Text.PlainText
            }
        }
        delegate: ToolRow {
            objectName: "recoveryDraft-" + modelData.id
            width: ListView.view.width
            title: modelData.name
            selected: page.selectedIds.indexOf(modelData.id) !== -1
            detail: selected ? "Selected" : Qt.formatDateTime(new Date(modelData.updated), Qt.DefaultLocaleShortDate)
            onPressAndHold: page.toggleDraft(modelData.id)
            onClicked: {
                if (page.selecting)
                    page.toggleDraft(modelData.id)
                else
                    pageStack.push(draftDetails, {draft:modelData})
            }
        }
        VerticalScrollDecorator {}
    }
    Row {
        id: selectionActions
        anchors.bottom: parent.bottom
        width: parent.width
        height: visible ? Theme.itemSizeSmall : 0
        visible: page.selecting
        CompactButton {
            width: parent.width / 2
            height: parent.height
            text: "Clear selection"
            onClicked: page.selectedIds = []
        }
        CompactButton {
            width: parent.width / 2
            height: parent.height
            primary: true
            text: "Discard selected"
            enabled: !office.busy
            onClicked: pageStack.push(discardSelected, {ids:page.selectedIds.slice()})
        }
    }

}
