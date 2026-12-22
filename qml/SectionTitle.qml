import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: heading
    property alias text: title.text
    width: parent.width
    height: visible ? Theme.itemSizeExtraSmall : 0

    Label {
        id: title
        anchors.right: parent.right
        anchors.rightMargin: Theme.horizontalPageMargin
        anchors.verticalCenter: parent.verticalCenter
        font.pixelSize: Theme.fontSizeSmall
        color: Theme.highlightColor
    }
}
