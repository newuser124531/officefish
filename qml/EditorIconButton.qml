import QtQuick 2.6
import Sailfish.Silica 1.0

CompactButton {
    id: button
    property string glyph

    Canvas {
        id: icon
        anchors.centerIn: parent
        width: Math.round(Theme.itemSizeExtraSmall * 0.46)
        height: width
        readonly property color ink: button.labelColour
        onInkChanged: requestPaint()
        onPaint: {
            var ctx = getContext("2d")
            ctx.reset()
            ctx.scale(width / 24, height / 24)
            ctx.lineCap = "round"
            ctx.lineJoin = "round"
            ctx.lineWidth = 1.7
            ctx.strokeStyle = ink
            ctx.fillStyle = ink
            ctx.beginPath()
            if (button.glyph === "select") {
                ctx.moveTo(5, 3)
                ctx.lineTo(19, 13)
                ctx.lineTo(13, 14)
                ctx.lineTo(15.5, 20)
                ctx.lineTo(12.5, 21)
                ctx.lineTo(10, 15)
                ctx.lineTo(5, 19)
                ctx.closePath()
                ctx.fill()
            } else if (button.glyph === "delete") {
                ctx.moveTo(4, 6)
                ctx.lineTo(20, 6)
                ctx.moveTo(9, 6)
                ctx.lineTo(9, 3)
                ctx.lineTo(15, 3)
                ctx.lineTo(15, 6)
                ctx.moveTo(6, 6)
                ctx.lineTo(7.5, 21)
                ctx.lineTo(16.5, 21)
                ctx.lineTo(18, 6)
                ctx.moveTo(10, 10)
                ctx.lineTo(10.5, 17)
                ctx.moveTo(14, 10)
                ctx.lineTo(13.5, 17)
                ctx.stroke()
            } else {
                if (button.glyph === "redo") {
                    ctx.translate(24, 0)
                    ctx.scale(-1, 1)
                }
                ctx.moveTo(8, 5)
                ctx.lineTo(3, 10)
                ctx.lineTo(8, 15)
                ctx.moveTo(3, 10)
                ctx.lineTo(14, 10)
                ctx.bezierCurveTo(22, 10, 23, 20, 14, 20)
                ctx.stroke()
            }
        }
    }
}
