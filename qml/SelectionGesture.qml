import QtQuick 2.6
import Sailfish.Silica 1.0

MouseArea {
    id: gesture
    property Item coordinates
    property bool allowHold: true
    property bool allowBackSwipe: false
    property bool holding: false
    property bool consumed: false
    property bool trackingBack: false
    property point down
    signal tappedAt(real viewportX, real viewportY)
    signal doubleTappedAt(real viewportX, real viewportY)
    signal heldAt(real viewportX, real viewportY)
    signal extendedTo(real viewportX, real viewportY)
    signal finished()
    signal backRequested()

    preventStealing: holding || trackingBack

    onPressed: {
        holding = false
        consumed = false
        trackingBack = false
        down = mapToItem(coordinates, mouse.x, mouse.y)
    }
    onClicked: if (!consumed) {
        var point = mapToItem(coordinates, mouse.x, mouse.y)
        tappedAt(point.x, point.y)
    }
    onDoubleClicked: if (!consumed) {
        var point = mapToItem(coordinates, mouse.x, mouse.y)
        doubleTappedAt(point.x, point.y)
    }
    onPressAndHold: {
        if (!allowHold || trackingBack) {
            mouse.accepted = false
        } else {
            holding = true
            consumed = true
            var point = mapToItem(coordinates, mouse.x, mouse.y)
            heldAt(point.x, point.y)
        }
    }
    onPositionChanged: if (pressed) {
        var point = mapToItem(coordinates, mouse.x, mouse.y)
        if (holding) {
            extendedTo(point.x, point.y)
        } else if (allowBackSwipe && down.x < Theme.itemSizeExtraSmall * 0.62) {
            var dx = point.x - down.x
            if (dx > Theme.paddingSmall / 2 && dx > 1.65 * Math.abs(point.y - down.y)) {
                trackingBack = true
                consumed = true
            }
        }
    }
    onReleased: {
        if (holding)
            finished()
        if (trackingBack) {
            var point = mapToItem(coordinates, mouse.x, mouse.y)
            var dx = point.x - down.x
            if (dx >= Theme.itemSizeExtraSmall && dx > 1.65 * Math.abs(point.y - down.y))
                backRequested()
        }
        holding = false
        trackingBack = false
    }
    onCanceled: {
        if (holding)
            finished()
        holding = false
        trackingBack = false
    }
}
