import QtQuick 2.6
import Sailfish.Silica 1.0

MouseArea {
    id: layer
    property Item paper
    property string mode: ""
    property string ink: "3053A4"
    property real widthMm: 0.6
    property int strokePage: -1
    property var samples: []
    property var trace: []
    property real previewWidth: 3
    signal stroke(int page, var points)
    signal dismiss()
    visible: !!mode
    enabled: visible && !office.busy
    preventStealing: true

    function sample(x, y, start) {
        var local = mapToItem(paper, x, y)
        var point = paper.pointAt(local.x, local.y, true)
        if (!point || (!start && point.page !== strokePage))
            return
        if (start) {
            strokePage = point.page
            var geometry = paper.layout.pages[paper.continuous ? point.page : 0]
            previewWidth = geometry ? Math.max(1, widthMm * geometry.scale) : 3
        }
        if (!start && samples.length > 0) {
            var prior = samples[samples.length - 1]
            if (Math.abs(prior.x - point.x) + Math.abs(prior.y - point.y) < 0.18)
                return
        }
        samples.push({x: point.x, y: point.y})
        trace.push(Qt.point(x, y))
        preview.requestPaint()
    }

    function reset() {
        samples = []
        trace = []
        strokePage = -1
        preview.requestPaint()
    }

    onPressed: { reset(); sample(mouse.x, mouse.y, true) }
    onPositionChanged: if (pressed && strokePage >= 0) sample(mouse.x, mouse.y, false)
    onReleased: {
        if (samples.length) {
            var compact = samples.length <= 4096 ? samples : samples.filter(function(point, index) {
                return index === samples.length - 1 || index % Math.ceil(samples.length / 4095) === 0
            })
            stroke(strokePage, compact)
        }
        reset()
    }
    onCanceled: reset()
    onVisibleChanged: if (!visible) reset()

    Canvas {
        id: preview
        anchors.fill: parent
        onPaint: {
            var pen = getContext("2d")
            pen.clearRect(0, 0, width, height)
            if (!layer.trace.length)
                return
            pen.strokeStyle = layer.mode === "erase" ? "#9b6161" : "#" + layer.ink
            pen.lineWidth = layer.mode === "erase" ? Theme.paddingSmall : layer.previewWidth
            pen.lineCap = "round"
            pen.lineJoin = "round"
            pen.beginPath()
            pen.moveTo(layer.trace[0].x, layer.trace[0].y)
            pen.lineTo(layer.trace[0].x + 0.05, layer.trace[0].y)
            for (var index = 1; index < layer.trace.length; ++index)
                pen.lineTo(layer.trace[index].x, layer.trace[index].y)
            pen.stroke()
        }
    }

    Button {
        anchors.right: parent.right
        anchors.rightMargin: Theme.horizontalPageMargin
        anchors.bottom: parent.bottom
        text: layer.mode === "erase" ? "Finish erasing" : "Finish drawing"
        onClicked: layer.dismiss()
    }
}
