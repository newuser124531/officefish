import QtQuick 2.6
import Sailfish.Silica 1.0

MouseArea {
    id: grip
    property Item coordinates
    property point tip
    property bool leading
    property point inset
    signal grabbed()
    signal moved(real viewportX, real viewportY)
    signal finished()

    width: Theme.itemSizeExtraSmall * 0.79
    height: width
    x: tip.x - width * (leading ? 0.78 : 0.22)
    y: tip.y - height * 0.22
    preventStealing: true
    Accessible.name: leading ? "Start of selection" : "End of selection"

    onPressed: {
        var down = mapToItem(coordinates, mouse.x, mouse.y)
        inset = Qt.point(tip.x - down.x, tip.y - down.y)
        grabbed()
    }
    onPositionChanged: if (pressed) {
        var point = mapToItem(coordinates, mouse.x, mouse.y)
        moved(point.x + inset.x, point.y + inset.y)
    }
    onReleased: finished()
    onCanceled: finished()

    Rectangle {
        width: Math.max(2, Math.round(Theme.paddingSmall / 3))
        height: parent.height * 0.39
        x: (parent.leading ? 0.78 : 0.22) * parent.width - width / 2
        y: parent.height * 0.20
        color: "#007d73"
    }

    Rectangle {
        width: parent.width * 0.34
        height: width
        radius: width / 2
        x: parent.leading ? parent.width * 0.78 - width : parent.width * 0.22
        y: parent.height * 0.50
        color: "#007d73"
        border.width: 1
        border.color: "#e5fff7"
    }
}
