import QtQuick 2.6
import Sailfish.Silica 1.0

Rectangle {
    id: ruler
    property bool columns
    property var edges: []
    property real scalePerMm: 0
    property real offset: 0
    property int selected: -1
    property bool interactive: false
    signal selectedAxis(int index)
    signal resizedAxis(int index, real millimetres)
    readonly property real extent: columns ? width : height
    readonly property int first: edgeIndex(offset)
    readonly property int last: edgeIndex(offset + extent)
    color: "#edf0ed"
    clip: true

    function edgeIndex(pixels) {
        if (edges.length < 2 || !scalePerMm)
            return -1
        var position = pixels / scalePerMm
        var lo = 0
        var hi = edges.length - 2
        while (lo < hi) {
            var middle = Math.floor((lo + hi) / 2)
            if (edges[middle + 1] <= position)
                lo = middle + 1
            else
                hi = middle
        }
        return lo
    }

    function letters(value) {
        var label = ""
        for (var n = value + 1; n > 0; n = Math.floor((n - 1) / 26))
            label = String.fromCharCode(65 + (n - 1) % 26) + label
        return label
    }

    Repeater {
        model: ruler.first < 0 ? 0 : ruler.last - ruler.first + 1
        delegate: Rectangle {
            readonly property int entry: ruler.first + index
            readonly property real start: ruler.edges[entry] * ruler.scalePerMm - ruler.offset
            readonly property real span: (ruler.edges[entry + 1] - ruler.edges[entry]) * ruler.scalePerMm
            x: ruler.columns ? start : 0
            y: ruler.columns ? 0 : start
            width: ruler.columns ? span : ruler.width
            height: ruler.columns ? ruler.height : span
            color: entry === ruler.selected ? "#dcebe1" : "transparent"
            border.width: 1
            border.color: entry === ruler.selected ? "#94b5a2" : "#cfd9d3"
            clip: true

            Text {
                anchors.fill: parent
                text: ruler.columns ? ruler.letters(parent.entry) : String(parent.entry + 1)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: Math.min(Theme.fontSizeExtraSmall,
                    Math.max(9, Math.min(parent.width, parent.height) * 0.62))
                font.bold: parent.entry === ruler.selected
                color: "#344b41"
            }
            MouseArea {
                anchors.fill: parent
                enabled: ruler.interactive && parent.span > 0
                preventStealing: true
                property real origin: 0
                property real delta: 0
                property bool edge: false
                onPressed: {
                    var point = mapToItem(ruler, mouse.x, mouse.y)
                    origin = ruler.columns ? point.x : point.y
                    edge = parent.span - (ruler.columns ? mouse.x : mouse.y)
                        <= Math.min(parent.span * 0.45, Theme.paddingSmall * 1.6)
                    delta = 0
                }
                onPositionChanged: if (pressed && edge) {
                    var point = mapToItem(ruler, mouse.x, mouse.y)
                    delta = (ruler.columns ? point.x : point.y) - origin
                }
                onReleased: {
                    if (edge && Math.abs(delta) >= Theme.paddingSmall / 2)
                        ruler.resizedAxis(parent.entry, Math.max(0.1, (parent.span + delta) / ruler.scalePerMm))
                    else
                        ruler.selectedAxis(parent.entry)
                    delta = 0
                }
                onCanceled: delta = 0
                Rectangle {
                    visible: parent.pressed && parent.edge
                    x: ruler.columns ? parent.width + parent.delta - width : 0
                    y: ruler.columns ? 0 : parent.height + parent.delta - height
                    width: ruler.columns ? 2 : parent.width
                    height: ruler.columns ? parent.height : 2
                    color: Theme.highlightColor
                }
            }
        }
    }
}
