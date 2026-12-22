import QtQuick 2.6
import Sailfish.Silica 1.0

Rectangle {
    id: panel
    objectName: "inlineEditor"
    property string heading
    property bool working
    readonly property alias draft: note.text
    signal applied(string value)
    signal cancelled()

    implicitHeight: contents.height
    color: Theme.rgba(Theme.highlightBackgroundColor, 0.12)

    function focusEditor() {
        if (visible && !working) {
            note.forceActiveFocus()
            Qt.inputMethod.show()
        }
    }

    Timer {
        id: focusDelay
        interval: 80
        onTriggered: panel.focusEditor()
    }
    Component.onCompleted: focusDelay.start()

    Column {
        id: contents
        width: parent.width

        Item {
            width: parent.width
            height: Theme.itemSizeExtraSmall

            Label {
                anchors.left: parent.left
                anchors.leftMargin: Theme.horizontalPageMargin
                anchors.right: actions.left
                anchors.rightMargin: Theme.paddingSmall
                anchors.verticalCenter: parent.verticalCenter
                font.pixelSize: Theme.fontSizeSmall
                font.bold: true
                text: panel.heading
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }

            Row {
                id: actions
                anchors.right: parent.right
                anchors.rightMargin: Theme.paddingSmall

                CompactButton {
                    text: "Cancel"
                    enabled: !panel.working
                    onClicked: panel.cancelled()
                }
                CompactButton {
                    objectName: "applyEdit"
                    text: "Add note"
                    primary: true
                    enabled: !panel.working && note.text.trim().length > 0
                    onClicked: {
                        Qt.inputMethod.commit()
                        panel.applied(note.text.trim())
                    }
                }
            }
        }

        SilicaFlickable {
            width: parent.width
            height: Math.min(note.height, 2 * Theme.itemSizeSmall)
            contentHeight: note.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            TextArea {
                id: note
                objectName: "textInput"
                width: parent.width
                readOnly: panel.working
                placeholderText: "Write a note"
                wrapMode: TextEdit.Wrap
                softwareInputPanelEnabled: true
            }
        }
    }
}
