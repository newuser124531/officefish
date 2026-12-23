import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: editor
    allowedOrientations: Orientation.All
    property string target: "shape"
    property var applyFill
    property string patternHex: "FFFFFF"
    property string firstHex: "5086B7"
    property string secondHex: "FFFFFF"
    property string kind: "solid"
    readonly property var resources: (office.document.details || {}).fillResources || ({})
    readonly property var patternIndices: (resources.patterns || []).map(function(sample, index) {
        return sample ? index : -1
    }).filter(function(index) { return index >= 0 })
    canAccept: !office.busy && !!applyFill && (kind !== "pattern" || pattern.currentIndex >= 0)
    onAccepted: {
        var fill = {type:kind}
        if (kind === "solid")
            fill.color = firstHex
        else if (kind === "gradient") {
            fill.angle = Number(angle.value)
            fill.radial = radial.checked
            fill.stops = [{position:0, color:firstHex}, {position:100, color:secondHex}]
        } else if (kind === "pattern") {
            fill.pattern = editor.patternIndices[pattern.currentIndex]
            fill.foreground = firstHex
            fill.background = patternHex
        }
        applyFill(fill)
    }
    function colour(title, current, action) {
        pageStack.push(colours, {title:title, currentValue:current, resetText:"Use default",
            choose:function(value) { action(value || current) }})
    }
    Component { id: colours; ColourPage {} }
    Component.onCompleted: office.edit("fillDetails", [])

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: rows.height
        Column {
            id: rows
            width: parent.width
            DialogHeader { title: editor.target === "slide" ? "Slide background" : "Object fill"; acceptText: "Apply" }
            ComboBox {
                label: "Fill"
                menu: ContextMenu {
                    MenuItem { text: "Solid"; onClicked: editor.kind = "solid" }
                    MenuItem { text: "Gradient"; onClicked: editor.kind = "gradient" }
                    MenuItem { text: "Pattern"; onClicked: editor.kind = "pattern" }
                    MenuItem { text: "None"; onClicked: editor.kind = "none" }
                }
            }
            ToolRow {
                title: editor.kind === "solid" ? "Colour" : "First colour"
                detail: "#" + editor.firstHex
                visible: editor.kind !== "none"
                onClicked: editor.colour(title, editor.firstHex, function(value) { editor.firstHex = value })
            }
            ToolRow {
                title: "Second colour"
                detail: "#" + editor.secondHex
                visible: editor.kind === "gradient"
                onClicked: editor.colour(title, editor.secondHex, function(value) { editor.secondHex = value })
            }
            TextSwitch { id: radial; text: "Radial gradient"; visible: editor.kind === "gradient" }
            Slider {
                id: angle
                width: parent.width
                visible: editor.kind === "gradient" && !radial.checked
                minimumValue: 0
                maximumValue: 360
                stepSize: 15
                valueText: value + "°"
                label: "Gradient angle"
            }
            ComboBox {
                id: pattern
                label: "Pattern"
                visible: editor.kind === "pattern"
                menu: ContextMenu {
                    Repeater {
                        model: editor.patternIndices
                        MenuItem { text: "Pattern %1".arg(index + 1) }
                    }
                }
            }
            ToolRow {
                title: "Background colour"
                detail: "#" + editor.patternHex
                visible: editor.kind === "pattern"
                onClicked: editor.colour(title, editor.patternHex, function(value) { editor.patternHex = value })
            }
        }
        VerticalScrollDecorator {}
    }
}
