import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: bar
    height: Theme.itemSizeSmall
    property string address: ""
    property bool entering: false
    property bool editable: true
    property bool working: false
    property alias value: field.text
    readonly property bool formula: entering && /^\s*=/.test(field.text)
    property int referenceStart: -1
    property int referenceEnd: -1

    signal begin()
    signal accept()
    signal cancel()
    signal functions()

    function focusEditor() {
        field.forceActiveFocus()
        Qt.inputMethod.show()
        showKeyboard.restart()
    }

    function replaceValue(text) {
        field.text = text
        field.cursorPosition = text.length
        referenceStart = -1
        referenceEnd = -1
    }

    function insertReference(address) {
        Qt.inputMethod.commit()
        var start = field.selectionStart
        var end = field.selectionEnd
        if (start === end && referenceStart >= 0 && field.cursorPosition === referenceEnd) {
            start = referenceStart
            end = referenceEnd
        }
        field.remove(start, end)
        field.insert(start, address)
        field.cursorPosition = start + address.length
        referenceStart = start
        referenceEnd = field.cursorPosition
        focusEditor()
    }

    function insertFunction(name) {
        Qt.inputMethod.commit()
        if (!formula) {
            replaceValue("=" + name + "(")
        } else {
            var start = field.selectionStart
            field.remove(start, field.selectionEnd)
            field.insert(start, name + "(")
            field.cursorPosition = start + name.length + 1
        }
        focusEditor()
    }

    function endEntry() {
        showKeyboard.stop()
        field.focus = false
        Qt.inputMethod.hide()
    }

    Timer {
        id: showKeyboard
        interval: 55
        onTriggered: if (bar.entering && field.activeFocus) Qt.inputMethod.show()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.primaryColor, 0.075)
        border.width: 1
        border.color: Theme.rgba(Theme.primaryColor, 0.14)
    }

    CompactButton {
        id: addressLabel
        anchors.left: parent.left
        anchors.leftMargin: Theme.paddingSmall
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, parent.width * 0.23)
        text: bar.address || "—"
        bold: true
        primary: true
        small: true
        enabled: bar.editable && !bar.working
        onClicked: bar.entering ? bar.focusEditor() : bar.begin()
    }

    Rectangle {
        id: inputShell
        anchors.left: addressLabel.right
        anchors.leftMargin: Theme.paddingSmall
        anchors.right: quickFunctions.visible ? quickFunctions.left : parent.right
        anchors.rightMargin: Theme.paddingSmall
        anchors.verticalCenter: parent.verticalCenter
        height: Theme.itemSizeExtraSmall * 0.85
        radius: Theme.paddingSmall
        clip: true
        color: Theme.rgba(Theme.primaryColor, 0.08)
        border.width: 1
        border.color: Theme.rgba(field.activeFocus ? Theme.highlightColor : Theme.primaryColor, 0.32)

        Label {
            x: Theme.paddingSmall
            width: parent.width - 2 * x
            anchors.verticalCenter: parent.verticalCenter
            visible: !field.text && !field.inputMethodComposing
            text: "Formula or value"
            color: Theme.secondaryColor
            font.pixelSize: Theme.fontSizeExtraSmall
            elide: Text.ElideRight
        }

        TextInput {
            id: field
            objectName: "formulaInput"
            anchors.fill: parent
            anchors.leftMargin: Theme.paddingSmall
            anchors.rightMargin: Theme.paddingSmall
            verticalAlignment: TextInput.AlignVCenter
            font.pixelSize: Theme.fontSizeSmall
            color: Theme.primaryColor
            selectionColor: Theme.highlightBackgroundColor
            selectedTextColor: Theme.primaryColor
            Accessible.name: "Formula or value"
            readOnly: !bar.editable || bar.working
            activeFocusOnPress: bar.editable
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            onActiveFocusChanged: if (activeFocus && bar.editable && !bar.entering && !bar.working) bar.begin()
            onTextChanged: {
                bar.referenceStart = -1
                bar.referenceEnd = -1
            }
            EnterKey.enabled: bar.entering && !bar.working
            EnterKey.iconSource: "image://theme/icon-m-enter-accept"
            EnterKey.onClicked: bar.accept()
            Keys.onReturnPressed: if (bar.entering && !bar.working) bar.accept()
            Keys.onEscapePressed: if (bar.entering && !bar.working) bar.cancel()
        }
    }

    TouchTextSelection {
        anchors.fill: inputShell
        visible: bar.editable && !bar.working
        textItem: field
        singleLine: true
        editable: true
    }

    CompactButton {
        id: quickFunctions
        anchors.right: confirm.visible ? confirm.left : parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.itemSizeExtraSmall
        visible: bar.editable
        text: "ƒx"
        Accessible.name: "Insert function"
        enabled: !bar.working
        onClicked: bar.functions()
    }
    CompactButton {
        id: confirm
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        width: Theme.itemSizeExtraSmall
        visible: bar.editable && bar.entering
        enabled: !bar.working
        text: "✓"
        Accessible.name: "Commit cell"
        onClicked: bar.accept()
    }
}
