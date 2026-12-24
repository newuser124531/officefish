import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: layer
    property Item paper
    property var drawing
    property bool lockAspect: false
    signal dragFinished(var start, var finish, bool keepRatio, string handle)
    clip: true

    readonly property var outline: {
        var points = drawing && drawing.points
        if (!paper || !points || points.length !== 8)
            return []
        var translated = []
        for (var index = 0; index < points.length; index += 2)
            translated.push(paper.overlayPoint({page:drawing.page, x:points[index], y:points[index + 1]}))
        return translated
    }
    readonly property point corner: outline.length ? outline[2] : Qt.point(-1, -1)
    readonly property point centre: outline.length
        ? Qt.point((outline[0].x + corner.x) / 2, (outline[0].y + corner.y) / 2) : Qt.point(-1, -1)
    readonly property point rotation: drawing && drawing.rotate
        ? paper.overlayPoint({page:drawing.page, x:drawing.rotate[0], y:drawing.rotate[1]}) : Qt.point(-1, -1)

    function insideFrame(x, y) {
        if (outline.length !== 4)
            return false
        var direction = 0
        for (var i = 0; i < 4; i++) {
            var a = outline[i], b = outline[(i + 1) % 4]
            var side = (b.x - a.x) * (y - a.y) - (b.y - a.y) * (x - a.x)
            if (direction * side < 0)
                return false
            if (side)
                direction = side
        }
        return direction !== 0
    }

    function gripAt(x, y, point) {
        var radius = Theme.itemSizeExtraSmall * 0.39
        return point.x >= 0 && point.y >= 0
            && Math.abs(point.x - x) <= radius && Math.abs(point.y - y) <= radius
    }

    Canvas {
        id: border
        anchors.fill: parent
        readonly property color stroke: Theme.highlightColor
        onStrokeChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.clearRect(0, 0, width, height)
            var frame = layer.outline
            if (!frame.length || frame.every(function(point) { return point.x === -1 && point.y === -1 }))
                return
            ctx.strokeStyle = stroke
            ctx.lineWidth = 2
            ctx.beginPath()
            for (var i = 0; i < frame.length; i++) {
                var dx = pointer.mode === "move" || (pointer.mode === "resize" && (i === 1 || i === 2)) ? pointer.dx : 0
                var dy = pointer.mode === "move" || (pointer.mode === "resize" && (i === 2 || i === 3)) ? pointer.dy : 0
                if (i === 0) ctx.moveTo(frame[i].x + dx, frame[i].y + dy)
                else ctx.lineTo(frame[i].x + dx, frame[i].y + dy)
            }
            ctx.closePath()
            ctx.stroke()
        }
    }
    onOutlineChanged: border.requestPaint()

    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: !!layer.drawing && layer.outline.length === 4
        preventStealing: true
        property string mode: ""
        property var start: null
        property point grabbed: Qt.point(0, 0)
        property point anchor: Qt.point(0, 0)
        property real dx: 0
        property real dy: 0

        function clear() {
            mode = ""
            start = null
            dx = 0
            dy = 0
            border.requestPaint()
        }
        onPressed: {
            if (layer.drawing.rotate && layer.gripAt(mouse.x, mouse.y, layer.rotation)) {
                mode = "rotate"
                anchor = layer.rotation
            } else if (layer.drawing.canResize && layer.gripAt(mouse.x, mouse.y, layer.corner)) {
                mode = "resize"
                anchor = layer.corner
            } else if (layer.drawing.canMove
                       && (layer.insideFrame(mouse.x, mouse.y) || layer.gripAt(mouse.x, mouse.y, layer.centre))) {
                mode = "move"
                anchor = layer.centre
            } else {
                mouse.accepted = false
                return
            }
            start = layer.paper.pointOnOverlayPage(layer.drawing.page, anchor.x, anchor.y)
            grabbed = Qt.point(mouse.x, mouse.y)
            if (!start) {
                clear()
                mouse.accepted = false
            }
        }
        onPositionChanged: {
            if (!start)
                return
            dx = mouse.x - grabbed.x
            dy = mouse.y - grabbed.y
            border.requestPaint()
        }
        onReleased: {
            var xDelta = mouse.x - grabbed.x, yDelta = mouse.y - grabbed.y
            var origin = start, action = mode
            var end = origin && layer.paper.pointOnOverlayPage(origin.page, anchor.x + xDelta, anchor.y + yDelta)
            clear()
            if (end && Math.abs(xDelta) + Math.abs(yDelta) > Theme.paddingSmall / 2)
                layer.dragFinished(origin, end, action === "resize" && layer.lockAspect, action)
        }
        onCanceled: clear()
    }

    Repeater {
        model: [
            {name:"Move object", key:"move", point:layer.centre, show:layer.drawing && layer.drawing.canMove},
            {name:"Resize object", key:"resize", point:layer.corner, show:layer.drawing && layer.drawing.canResize},
            {name:"Rotate object", key:"rotate", point:layer.rotation, show:layer.drawing && layer.drawing.rotate}
        ]
        delegate: Rectangle {
            width: Theme.paddingMedium
            height: width
            x: modelData.point.x - width / 2 + (pointer.mode === modelData.key ? pointer.dx : 0)
            y: modelData.point.y - height / 2 + (pointer.mode === modelData.key ? pointer.dy : 0)
            visible: !!modelData.show && modelData.point.x >= 0 && modelData.point.y >= 0
            radius: modelData.key === "resize" ? 2 : width / 2
            color: Theme.highlightColor
            border.color: Theme.primaryColor
            border.width: 1
            Accessible.name: modelData.name
        }
    }
}
