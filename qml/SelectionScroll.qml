import QtQuick 2.6
import Sailfish.Silica 1.0

Timer {
    id: scroll
    property Flickable viewport
    property point pointer
    property bool tracking
    property bool horizontal
    signal scrolled()

    function velocity(position, extent) {
        var edge = Math.min(Theme.itemSizeExtraSmall * 0.65, extent / 4)
        if (position < edge)
            return -Math.min(27, Math.max(1, (edge - position) * 0.30))
        if (position > extent - edge)
            return Math.min(27, Math.max(1, (position - extent + edge) * 0.30))
        return 0
    }

    readonly property real dx: horizontal && viewport ? velocity(pointer.x, viewport.width) : 0
    readonly property real dy: viewport ? velocity(pointer.y, viewport.height) : 0
    interval: 30
    repeat: true
    running: tracking && viewport && (!!dx || !!dy)

    onTriggered: {
        var x = Math.max(0, Math.min(viewport.contentWidth - viewport.width, viewport.contentX + dx))
        var y = Math.max(0, Math.min(viewport.contentHeight - viewport.height, viewport.contentY + dy))
        if (x !== viewport.contentX || y !== viewport.contentY) {
            viewport.contentX = x
            viewport.contentY = y
            scrolled()
        }
    }
}
