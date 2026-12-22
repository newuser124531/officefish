import QtQuick 2.6
import Sailfish.Silica 1.0

MouseArea {
    id: gesture
    property Item coordinates
    property bool allowHold: true
    property bool allowBackSwipe: false
    property bool allowPageSwipe: false
    property bool trackingPage: false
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
    signal pageSwiped(int direction)

    preventStealing: holding || trackingBack || trackingPage

    onPressed: {
        holding = false
        consumed = false
        trackingBack = false
        trackingPage = false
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
        if (!allowHold || trackingBack || trackingPage) {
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
        } else if (allowPageSwipe) {
            var horizontal = point.x - down.x
            if (Math.abs(horizontal) > Theme.paddingSmall && Math.abs(horizontal) > 1.65 * Math.abs(point.y - down.y)) {
                trackingPage = true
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
        if (trackingPage) {
            var end = mapToItem(coordinates, mouse.x, mouse.y)
            var distance = end.x - down.x
            if (Math.abs(distance) >= Theme.itemSizeExtraSmall)
                pageSwiped(distance < 0 ? 1 : -1)
        }
        holding = false
        trackingBack = false
        trackingPage = false
    }
    onCanceled: {
        if (holding)
            finished()
        holding = false
        trackingBack = false
        trackingPage = false
    }
}
