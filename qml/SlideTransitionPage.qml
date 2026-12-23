import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: editor
    allowedOrientations: Orientation.All
    property var transition: ({})
    property var applyTransition
    readonly property var effects: ["none", "fade", "push", "wipe"]
    readonly property var directions: [2, 3, 4, 5]
    canAccept: !office.busy && (click.checked || timed.checked) && !!applyTransition

    onAccepted: applyTransition({
        effect: effects[effect.currentIndex],
        direction: directions[direction.currentIndex],
        duration: Math.round(duration.value * 1000),
        onClick: click.checked,
        timed: timed.checked,
        delay: Math.round(delay.value * 1000),
        all: all.checked
    })

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: rows.height
        Column {
            id: rows
            width: parent.width
            DialogHeader { title: "Slide transition"; acceptText: "Apply" }
            ComboBox {
                id: effect
                label: "Effect"
                currentIndex: editor.transition.type > 0 && editor.transition.type < 4 ? editor.transition.type : 0
                menu: ContextMenu {
                    MenuItem { text: "None" }
                    MenuItem { text: "Fade" }
                    MenuItem { text: "Push" }
                    MenuItem { text: "Wipe" }
                }
            }
            ComboBox {
                id: direction
                label: "Direction"
                currentIndex: Math.max(0, editor.directions.indexOf(editor.transition.option))
                visible: effect.currentIndex > 1
                menu: ContextMenu {
                    MenuItem { text: "From left" }
                    MenuItem { text: "From top" }
                    MenuItem { text: "From right" }
                    MenuItem { text: "From bottom" }
                }
            }
            Slider {
                id: duration
                label: "Duration"
                width: parent.width
                visible: effect.currentIndex > 0
                minimumValue: 0.25
                maximumValue: 10
                stepSize: 0.25
                value: editor.transition.duration > 0 ? Math.min(maximumValue, editor.transition.duration / 1000) : 1
                valueText: "%1 s".arg(value)
            }
            TextSwitch { id: click; text: "Advance on click"; checked: editor.transition.onClick !== false }
            TextSwitch { id: timed; text: "Advance automatically"; checked: !!editor.transition.after }
            Slider {
                id: delay
                label: "Delay before advancing"
                width: parent.width
                visible: timed.checked
                minimumValue: 1
                maximumValue: 300
                stepSize: 1
                value: editor.transition.afterDuration > 0 ? Math.min(maximumValue, editor.transition.afterDuration / 1000) : 5
                valueText: "%1 s".arg(value)
            }
            TextSwitch { id: all; text: "Apply to all slides" }
        }
        VerticalScrollDecorator {}
    }
}
