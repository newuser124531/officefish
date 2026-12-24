import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: layer
    property Item paper
    property var drawing
    property bool lockAspect: false
    property bool crossPages: false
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

    function distance(x, y) { return Math.sqrt(x * x + y * y) }

    function gripAt(x, y, point, radius) {
        return !(point.x === -1 && point.y === -1)
            && distance(point.x - x, point.y - y) <= radius
    }

    function hitBody(x, y) {
        if (insideFrame(x, y))
            return true
        // Straight lines can have a frame with no area. Accept taps near any edge.
        for (var i = 0; i < outline.length; i++) {
            var a = outline[i], b = outline[(i + 1) % outline.length]
            var dx = b.x - a.x, dy = b.y - a.y, length = dx * dx + dy * dy
            var t = length > 0 ? Math.max(0, Math.min(1, ((x - a.x) * dx + (y - a.y) * dy) / length)) : 0
            if (distance(x - a.x - t * dx, y - a.y - t * dy) <= Theme.paddingSmall)
                return true
        }
        return false
    }

    function resizeOffset(dx, dy) {
        var a = outline[0], b = outline[1], d = outline[3]
        var ux = b.x - a.x, uy = b.y - a.y, vx = d.x - a.x, vy = d.y - a.y
        var u2 = ux * ux + uy * uy, v2 = vx * vx + vy * vy
        if (!lockAspect || u2 < 1 || v2 < 1)
            return Qt.point(dx, dy)
        var u = (dx * ux + dy * uy) / u2, v = (dx * vx + dy * vy) / v2
        var growth = Math.max(-0.95, Math.abs(u) > Math.abs(v) ? u : v)
        return Qt.point(growth * (ux + vx), growth * (uy + vy))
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
                var delta = pointer.previewOffset(i, frame)
                var dx = delta.x, dy = delta.y
                if (i === 0) ctx.moveTo(frame[i].x + dx, frame[i].y + dy)
                else ctx.lineTo(frame[i].x + dx, frame[i].y + dy)
            }
            ctx.closePath()
            ctx.stroke()
        }
    }
    onOutlineChanged: border.requestPaint()

    Timer {
        interval: 25
        repeat: true
        running: layer.crossPages && pointer.pressed && pointer.mode === "move" && !!pointer.start
            && layer.distance(pointer.last.x - pointer.grabbed.x, pointer.last.y - pointer.grabbed.y) > Theme.paddingSmall
        onTriggered: {
            layer.paper.scrollDrawingDrag(pointer.last.y)
            pointer.updatePreview()
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        enabled: !!layer.drawing && layer.outline.length === 4
        preventStealing: true
        property string mode: ""
        property var start: null
        property point grabbed: Qt.point(0, 0)
        property point anchor: Qt.point(0, 0)
        property point last: Qt.point(0, 0)
        property real initialOffset: 0
        property real dx: 0
        property real dy: 0

        function previewOffset(index, frame) {
            if (mode === "move")
                return Qt.point(dx, dy)
            if (mode !== "resize" || index === 0)
                return Qt.point(0, 0)
            if (index === 2)
                return Qt.point(dx, dy)
            var from = frame[0], to = frame[index]
            var u = to.x - from.x, v = to.y - from.y, length = u * u + v * v
            var scale = length ? (dx * u + dy * v) / length : 0
            return Qt.point(scale * u, scale * v)
        }

        function clear() {
            mode = ""
            start = null
            dx = 0
            dy = 0
            border.requestPaint()
        }
        function updatePreview() {
            var x = last.x - grabbed.x, y = last.y - grabbed.y
            var delta = mode === "resize" ? layer.resizeOffset(x, y) : Qt.point(x, y)
            dx = delta.x
            dy = delta.y + (layer.crossPages && mode === "move" ? layer.paper.verticalOffset - initialOffset : 0)
            border.requestPaint()
        }
        onPressed: {
            var radius = Theme.itemSizeExtraSmall * 0.43
            var cornerRadius = Math.min(radius, Math.max(Theme.paddingSmall,
                layer.distance(layer.corner.x - layer.centre.x, layer.corner.y - layer.centre.y) * 0.65))
            if (layer.drawing.rotate && layer.gripAt(mouse.x, mouse.y, layer.rotation, radius)) {
                mode = "rotate"
                anchor = layer.rotation
            } else if (layer.drawing.canResize && layer.gripAt(mouse.x, mouse.y, layer.corner, cornerRadius)) {
                mode = "resize"
                anchor = layer.corner
            } else if (layer.drawing.canMove && (layer.hitBody(mouse.x, mouse.y)
                       || layer.gripAt(mouse.x, mouse.y, layer.centre, radius))) {
                mode = "move"
                anchor = layer.centre
            } else {
                mouse.accepted = false
                return
            }
            start = layer.paper.pointOnOverlayPage(layer.drawing.page, anchor.x, anchor.y)
            grabbed = last = Qt.point(mouse.x, mouse.y)
            initialOffset = layer.crossPages ? layer.paper.verticalOffset : 0
            if (!start) {
                clear()
                mouse.accepted = false
            }
        }
        onPositionChanged: {
            if (!start)
                return
            last = Qt.point(mouse.x, mouse.y)
            updatePreview()
        }
        onReleased: {
            var xDelta = mouse.x - grabbed.x, yDelta = mouse.y - grabbed.y
            var origin = start, action = mode
            var finger = origin && layer.crossPages && action === "move"
                ? layer.paper.pointFromOverlay(mouse.x, mouse.y, true) : null
            var destination = finger ? finger.page : origin ? origin.page : -1
            var delta = action === "resize" ? layer.resizeOffset(xDelta, yDelta) : Qt.point(xDelta, yDelta)
            var end = origin && layer.paper.pointOnOverlayPage(destination, anchor.x + delta.x, anchor.y + delta.y)
            var distance = Math.abs(xDelta) + Math.abs(yDelta)
            if (layer.crossPages && action === "move")
                distance += Math.abs(layer.paper.verticalOffset - initialOffset)
            clear()
            if (end && distance > Theme.paddingSmall / 2)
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
