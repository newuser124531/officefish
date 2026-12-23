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
        if (!points || points.length !== 8)
            return []
        var translated = []
        for (var index = 0; index < points.length; index += 2)
            translated.push(paper.overlayPoint({page:drawing.page, x:points[index], y:points[index + 1]}))
        return translated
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
            ctx.moveTo(frame[0].x, frame[0].y)
            for (var index = 1; index < frame.length; index++)
                ctx.lineTo(frame[index].x, frame[index].y)
            ctx.closePath()
            ctx.stroke()
        }
    }
    onOutlineChanged: border.requestPaint()

    Repeater {
        model: layer.drawing ? [
            {title:"Move object", shape:"move", x:(layer.drawing.points[0] + layer.drawing.points[4]) / 2,
                y:(layer.drawing.points[1] + layer.drawing.points[5]) / 2, available:layer.drawing.canMove},
            {title:"Resize object", shape:"resize", x:layer.drawing.points[4], y:layer.drawing.points[5],
                available:layer.drawing.canResize},
            {title:"Rotate object", shape:"rotate", x:(layer.drawing.rotate || [0, 0])[0],
                y:(layer.drawing.rotate || [0, 0])[1], available:!!layer.drawing.rotate}
        ] : []
        delegate: MouseArea {
            id: handle
            readonly property var point: ({page:layer.drawing.page, x:modelData.x, y:modelData.y})
            readonly property point anchor: layer.paper.overlayPoint(point)
            property var origin: null
            property point pressedAt: Qt.point(0, 0)
            property point offset: Qt.point(0, 0)
            width: Theme.itemSizeExtraSmall
            height: width
            x: anchor.x - width / 2
            y: anchor.y - height / 2
            visible: modelData.available && anchor.x >= 0 && anchor.y >= 0
                     && anchor.x <= layer.width && anchor.y <= layer.height
            preventStealing: true
            Accessible.name: modelData.title
            onPressed: {
                origin = point
                pressedAt = mapToItem(layer, mouse.x, mouse.y)
            }
            onPositionChanged: {
                if (pressed) {
                    var location = mapToItem(layer, mouse.x, mouse.y)
                    offset = Qt.point(location.x - pressedAt.x, location.y - pressedAt.y)
                }
            }
            onReleased: {
                var target = layer.paper.pointFromOverlay(anchor.x + offset.x, anchor.y + offset.y)
                if (origin && target && target.page === origin.page && Math.abs(offset.x) + Math.abs(offset.y) > 4)
                    layer.dragFinished(origin, target, modelData.shape === "resize" && layer.lockAspect, modelData.shape)
                origin = null
                offset = Qt.point(0, 0)
            }
            onCanceled: {
                origin = null
                offset = Qt.point(0, 0)
            }
            Rectangle {
                x: (handle.width - width) / 2 + handle.offset.x
                y: (handle.height - height) / 2 + handle.offset.y
                width: Theme.paddingLarge
                height: width
                radius: modelData.shape === "move" ? width / 2 : 2
                color: Theme.highlightColor
                border.color: Theme.primaryColor
                border.width: 1
            }
        }
    }
}
