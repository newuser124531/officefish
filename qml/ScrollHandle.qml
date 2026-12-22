import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: rail
    objectName: "pageScrollHandle"
    property var viewport
    readonly property real range: viewport ? Math.max(0, viewport.contentHeight - viewport.height) : 0
    readonly property real thumbHeight: viewport && viewport.contentHeight > 0
        ? Math.min(height, Math.max(Theme.itemSizeExtraSmall, height * viewport.height / viewport.contentHeight)) : height
    readonly property real travel: Math.max(0, height - thumbHeight)
    readonly property real thumbY: viewport && range > 0 ? travel * viewport.contentY / range : 0
    visible: range > 1 && travel > 0

    Rectangle {
        width: Math.max(2, Math.round(Theme.paddingSmall * 0.32))
        height: parent.height
        anchors.horizontalCenter: parent.horizontalCenter
        radius: width / 2
        color: Theme.rgba(Theme.primaryColor, 0.12)
    }
    Rectangle {
        width: Math.max(4, Math.round(Theme.paddingSmall * (touch.pressed ? 0.85 : 0.58)))
        height: rail.thumbHeight
        y: rail.thumbY
        anchors.horizontalCenter: parent.horizontalCenter
        radius: width / 2
        color: Theme.rgba(Theme.highlightColor, touch.pressed ? 1 : 0.8)
    }
    MouseArea {
        id: touch
        anchors.fill: parent
        preventStealing: true
        property real grab: 0

        function seek(y) {
            if (rail.viewport && rail.travel > 0)
                rail.viewport.contentY = rail.range * Math.min(1, Math.max(0, (y - grab) / rail.travel))
        }

        onPressed: {
            rail.viewport.cancelFlick()
            grab = mouse.y >= rail.thumbY && mouse.y <= rail.thumbY + rail.thumbHeight
                   ? mouse.y - rail.thumbY : rail.thumbHeight / 2
            seek(mouse.y)
        }
        onPositionChanged: if (pressed) seek(mouse.y)
    }
}
