import QtQuick 2.6
import Sailfish.Silica 1.0

BackgroundItem {
    id: row
    property string title
    property string detail
    property bool selected: false

    width: parent.width
    height: visible ? Math.max(Theme.itemSizeSmall, name.implicitHeight + 2 * Theme.paddingSmall) : 0
    Accessible.role: Accessible.Button
    Accessible.name: detail ? title + ", " + detail : title
    Accessible.checkable: selected
    Accessible.checked: selected

    Label {
        id: name
        anchors.left: parent.left
        anchors.leftMargin: Theme.horizontalPageMargin
        anchors.right: row.detail ? value.left : parent.right
        anchors.rightMargin: Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        text: row.title
        textFormat: Text.PlainText
        font.pixelSize: Theme.fontSizeSmall
        wrapMode: Text.WordWrap
        color: row.selected ? Theme.highlightColor : Theme.primaryColor
        opacity: row.enabled ? 1 : 0.55
    }
    Label {
        id: value
        anchors.right: parent.right
        anchors.rightMargin: Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(implicitWidth, row.width * 0.36)
        text: row.detail
        textFormat: Text.PlainText
        color: Theme.secondaryColor
        elide: Text.ElideRight
        font.pixelSize: Theme.fontSizeExtraSmall
    }
}
