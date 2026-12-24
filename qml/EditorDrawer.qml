import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: drawer
    property string title
    property Component panel
    property real inset
    property real slide: 0
    property bool canGoBack: false
    signal goBack()
    signal dismiss()
    visible: panel !== null
    enabled: visible
    onVisibleChanged: slide = 0

    Rectangle {
        anchors.fill: parent
        color: "#740e1010"
        MouseArea { anchors.fill: parent; onClicked: drawer.dismiss() }
    }

    Rectangle {
        id: card
        objectName: "editorDrawerCard"
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.leftMargin: Theme.paddingMedium
        anchors.rightMargin: Theme.paddingMedium
        anchors.bottom: parent.bottom
        anchors.bottomMargin: Theme.paddingMedium
        readonly property real limit: Math.max(0, Math.min(drawer.height * 0.72,
                                             drawer.height - drawer.inset - 2 * Theme.paddingMedium))
        height: Math.min(limit, heading.height + (body.item ? body.item.implicitHeight : limit))
        radius: Theme.paddingMedium
        color: Theme.primaryColor.r + Theme.primaryColor.g + Theme.primaryColor.b > 1.5
               ? Qt.darker(Theme.highlightBackgroundColor, 3.2)
               : Qt.tint("#f7f6f3", Theme.rgba(Theme.highlightBackgroundColor, 0.1))
        border.width: 1
        border.color: Theme.rgba(Theme.primaryColor, 0.2)
        clip: true
        transform: Translate { y: drawer.slide }

        MouseArea { anchors.fill: parent }
        Item {
            id: heading
            width: parent.width
            height: Theme.itemSizeSmall

            Rectangle {
                width: Theme.itemSizeExtraSmall * 0.45
                height: 3
                radius: 2
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: parent.top
                anchors.topMargin: Theme.paddingSmall / 2
                color: Theme.secondaryColor
            }

            Label {
                anchors.left: backButton.visible ? backButton.right : parent.left
                anchors.leftMargin: backButton.visible ? Theme.paddingSmall : Theme.horizontalPageMargin
                anchors.right: closeDrawer.left
                anchors.rightMargin: Theme.paddingSmall
                anchors.verticalCenter: parent.verticalCenter
                text: drawer.title
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.primaryColor
                font.pixelSize: Theme.fontSizeMedium
                font.bold: true
            }
            MouseArea {
                anchors.fill: parent
                preventStealing: true
                property real pressY
                property real pressX
                onPressed: { pressY = mouse.y; pressX = mouse.x }
                onPositionChanged: {
                    var dy = mouse.y + drawer.slide - pressY
                    if (dy > 0 && dy > Math.abs(mouse.x - pressX))
                        drawer.slide = dy
                }
                onReleased: {
                    if (drawer.slide >= Theme.itemSizeExtraSmall * 0.7)
                        drawer.dismiss()
                    drawer.slide = 0
                }
                onCanceled: drawer.slide = 0
            }
            CompactButton {
                id: backButton
                objectName: "backEditorDrawer"
                visible: drawer.canGoBack
                anchors.left: parent.left
                anchors.leftMargin: Theme.paddingSmall
                anchors.verticalCenter: parent.verticalCenter
                text: "‹"
                labelSize: Theme.fontSizeLarge
                Accessible.name: "Back"
                onClicked: drawer.goBack()
            }
            CompactButton {
                id: closeDrawer
                objectName: "dismissEditorDrawer"
                anchors.right: parent.right
                anchors.rightMargin: Theme.paddingSmall
                anchors.verticalCenter: parent.verticalCenter
                text: "Close"
                onClicked: drawer.dismiss()
            }
        }
        Rectangle {
            anchors.top: heading.bottom
            width: parent.width
            height: 1
            color: Theme.rgba(Theme.primaryColor, 0.16)
        }
        Loader {
            id: body
            anchors.top: heading.bottom
            anchors.bottom: parent.bottom
            width: parent.width
            sourceComponent: drawer.panel
        }
    }

    // This drawer lives inside the document page, so a native page pop would close
    // the document. Use the same forward swipe from the left edge inside the drawer.
    MouseArea {
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: Theme.paddingMedium
        enabled: drawer.canGoBack
        preventStealing: true
        property point start
        onPressed: start = Qt.point(mouse.x, mouse.y)
        onReleased: {
            var dx = mouse.x - start.x, dy = mouse.y - start.y
            if (dx >= Theme.itemSizeExtraSmall && dx > Math.abs(dy))
                drawer.goBack()
        }
    }
}
