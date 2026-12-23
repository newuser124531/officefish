import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: dialog
    allowedOrientations: Orientation.All
    property bool signature: true
    property var strokes: []
    signal drawn(string image)
    canAccept: strokes.length > 0 && !pen.pressed && !pad.painting
    onAccepted: drawn(pad.toDataURL("image/png"))

    Column {
        width: parent.width
        DialogHeader { title: dialog.signature ? "Draw a signature" : "Draw freehand"; acceptText: "Insert" }
        Label {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            text: "Draw with your finger."
            wrapMode: Text.WordWrap
        }
        Rectangle {
            x: Theme.horizontalPageMargin
            width: parent.width - 2 * x
            height: width / 2.8
            color: "#f6f3ef"
            radius: Theme.paddingSmall
            clip: true

            Canvas {
                id: pad
                anchors.fill: parent
                property bool painting: false
                onPaint: {
                    var context = getContext("2d")
                    context.clearRect(0, 0, width, height)
                    context.strokeStyle = "#18304e"
                    context.fillStyle = "#18304e"
                    context.lineWidth = Math.max(2, width / 220)
                    context.lineCap = "round"
                    context.lineJoin = "round"
                    dialog.strokes.forEach(function(stroke) {
                        context.beginPath()
                        if (stroke.length === 1) {
                            context.arc(stroke[0].x * width, stroke[0].y * height, context.lineWidth / 2, 0, 2 * Math.PI)
                            context.fill()
                            return
                        }
                        context.moveTo(stroke[0].x * width, stroke[0].y * height)
                        for (var index = 1; index < stroke.length; ++index)
                            context.lineTo(stroke[index].x * width, stroke[index].y * height)
                        context.stroke()
                    })
                    painting = false
                }

                MouseArea {
                    id: pen
                    anchors.fill: parent
                    preventStealing: true
                    function point(mouse) {
                        return {x:Math.min(1, Math.max(0, mouse.x / width)),
                            y:Math.min(1, Math.max(0, mouse.y / height))}
                    }
                    onPressed: {
                        dialog.strokes = dialog.strokes.concat([[point(mouse)]])
                        pad.painting = true
                        pad.requestPaint()
                    }
                    onPositionChanged: {
                        if (!pressed)
                            return
                        var stroke = dialog.strokes[dialog.strokes.length - 1]
                        if (stroke) {
                            stroke.push(point(mouse))
                            pad.painting = true
                            pad.requestPaint()
                        }
                    }
                }
            }
        }
        Button {
            anchors.horizontalCenter: parent.horizontalCenter
            text: "Clear"
            enabled: dialog.strokes.length > 0
            onClicked: {
                dialog.strokes = []
                pad.requestPaint()
            }
        }
    }
}
