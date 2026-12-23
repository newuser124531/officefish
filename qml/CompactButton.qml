import QtQuick 2.6
import Sailfish.Silica 1.0

BackgroundItem {
    id: control
    property alias text: caption.text
    property bool primary: false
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

    Rectangle {
        anchors.fill: parent
        anchors.margins: Theme.paddingSmall / 2
        radius: Theme.paddingMedium
        color: control.primary ? Theme.rgba(Theme.highlightBackgroundColor, 0.22) : "transparent"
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
}
