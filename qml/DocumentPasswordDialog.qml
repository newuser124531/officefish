import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog
    allowedOrientations: Orientation.All
    canAccept: !office.busy && first.text.length > 0 && first.text === confirmation.text
    onAccepted: office.edit("setDocumentPassword", [first.text])

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            DialogHeader {
                title: office.document.protectedFile ? "Change document password" : "Add document password"
                acceptText: "Apply"
            }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: "The password takes effect when you save. Keep a copy of it somewhere safe."
                wrapMode: Text.Wrap
            }
            TextField {
                id: first
                width: parent.width
                label: "New password"
                placeholderText: label
                echoMode: TextInput.Password
                inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                softwareInputPanelEnabled: true
                EnterKey.enabled: text.length > 0
                EnterKey.onClicked: confirmation.forceActiveFocus()
            }
            TextField {
                id: confirmation
                width: parent.width
                label: "Confirm password"
                placeholderText: label
                echoMode: TextInput.Password
                inputMethodHints: first.inputMethodHints
                softwareInputPanelEnabled: true
                EnterKey.enabled: dialog.canAccept
                EnterKey.onClicked: dialog.accept()
            }
        }
        VerticalScrollDecorator {}
    }
}
