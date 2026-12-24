import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: control
    property alias text: caption.text
    property bool primary: false
    property bool keepTouch: false
    readonly property bool highlighted: pointer.pressed && pointer.containsMouse
    signal clicked()
    property bool small: false
    property color labelColour: highlighted || primary ? Theme.highlightColor : Theme.primaryColor
    property int labelSize: small ? Theme.fontSizeExtraSmall : Theme.fontSizeSmall
    property alias bold: caption.font.bold
    property alias italic: caption.font.italic
    property alias underline: caption.font.underline

    width: implicitWidth
    height: implicitHeight
    implicitWidth: caption.implicitWidth + 2 * Theme.paddingMedium
    implicitHeight: Theme.itemSizeExtraSmall
    opacity: enabled ? 1 : Theme.opacityLow
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (enabled) clicked()
    activeFocusOnTab: enabled
    Keys.onReturnPressed: if (enabled) clicked()
    Keys.onSpacePressed: if (enabled) clicked()

    Rectangle {
        anchors.fill: parent
        anchors.margins: Theme.paddingSmall / 2
        radius: Theme.paddingMedium
        color: control.primary || control.highlighted
               ? Theme.rgba(Theme.highlightBackgroundColor, control.highlighted ? 0.45 : 0.22) : "transparent"
        border.width: control.primary ? 1 : 0
        border.color: Theme.rgba(Theme.highlightColor, 0.5)
    }

    Label {
        id: caption
        anchors.fill: parent
        anchors.leftMargin: Theme.paddingSmall
        anchors.rightMargin: Theme.paddingSmall
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        font.pixelSize: control.labelSize
        color: control.labelColour
        elide: Text.ElideRight
        textFormat: Text.PlainText
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        preventStealing: control.keepTouch
        onClicked: control.clicked()
    }
}
