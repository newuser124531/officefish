import QtQuick 2.6
import Sailfish.Silica 1.0

Column {
    id: bar
    property bool replaceAllowed: false
    property var result: ({})
    property bool matchCase: false
    property bool whole: false
    property bool replacing: false
    readonly property bool ready: query.text.trim().length > 0 && !office.busy
    signal find(string query, bool matchCase, bool whole, bool forward)
    signal replace(string query, string value, bool matchCase, bool whole, bool all)
    signal dismiss()

    function focusQuery() { query.forceActiveFocus(); Qt.inputMethod.show() }
    function next(forward) {
        if (ready) {
            Qt.inputMethod.commit()
            find(query.text, matchCase, whole, forward)
        }
    }

    Row {
        width: parent.width
        TextField {
            id: query
            width: Math.max(0, parent.width - 3 * Theme.itemSizeExtraSmall)
            label: "Find text"
            placeholderText: label
            softwareInputPanelEnabled: true
            EnterKey.enabled: bar.ready
            EnterKey.onClicked: bar.next(true)
        }
        CompactButton {
            width: Theme.itemSizeExtraSmall
            text: "↑"
            Accessible.name: "Previous match"
            enabled: bar.ready
            onClicked: bar.next(false)
        }
        CompactButton {
            width: Theme.itemSizeExtraSmall
            text: "↓"
            Accessible.name: "Next match"
            enabled: bar.ready
            onClicked: bar.next(true)
        }
        CompactButton {
            width: Theme.itemSizeExtraSmall
            text: "×"
            Accessible.name: "Close search"
            onClicked: bar.dismiss()
        }
    }

    Row {
        width: parent.width
        height: Theme.itemSizeExtraSmall
        CompactButton {
            width: parent.width / 4
            height: parent.height
            small: true
            text: "Case"
            primary: bar.matchCase
            onClicked: bar.matchCase = !bar.matchCase
        }
        CompactButton {
            width: parent.width / 4
            height: parent.height
            small: true
            text: "Whole words"
            primary: bar.whole
            onClicked: bar.whole = !bar.whole
        }
        CompactButton {
            width: parent.width / 4
            height: parent.height
            small: true
            visible: bar.replaceAllowed
            text: "Replace"
            primary: bar.replacing
            onClicked: bar.replacing = !bar.replacing
        }
        Label {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width / 4
            horizontalAlignment: Text.AlignHCenter
            font.pixelSize: Theme.fontSizeExtraSmall
            text: bar.result.replaced >= 0 ? "%1 replaced".arg(bar.result.replaced)
                  : bar.result.count === undefined ? ""
                  : bar.result.count === 0 ? "No matches"
                  : "%1 matches".arg(bar.result.count)
        }
    }

    Row {
        width: parent.width
        visible: bar.replacing && bar.replaceAllowed
        TextField {
            id: replacement
            width: parent.width / 2
            label: "Replace with"
            placeholderText: label
        }
        CompactButton {
            width: parent.width / 4
            small: true
            text: "Once"
            enabled: bar.ready
            onClicked: { Qt.inputMethod.commit(); bar.replace(query.text, replacement.text, bar.matchCase, bar.whole, false) }
        }
        CompactButton {
            width: parent.width / 4
            small: true
            text: "All"
            enabled: bar.ready
            onClicked: { Qt.inputMethod.commit(); bar.replace(query.text, replacement.text, bar.matchCase, bar.whole, true) }
        }
    }
}
