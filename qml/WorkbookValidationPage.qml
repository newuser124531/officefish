import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: editor
    allowedOrientations: Orientation.All
    readonly property var kinds: ["whole", "decimal", "list", "length", "date", "time", "custom", "none"]
    readonly property var operators: ["between", "outside", "equal", "different", "greater", "minimum", "less", "maximum"]
    readonly property string kind: kinds[type.currentIndex]
    readonly property bool usesComparison: kind !== "list" && kind !== "custom" && kind !== "none"
    readonly property bool needsUpper: usesComparison && comparison.currentIndex <= 1
    canAccept: !office.busy && (kind === "none" || (first.text.trim() && (!needsUpper || last.text.trim())))
    onAccepted: office.edit("officeFishDataValidation", [{
        kind: kind, operator: operators[comparison.currentIndex], first: first.text.trim(),
        last: last.text.trim(), allowBlank: allowBlank.checked
    }])

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            DialogHeader { title: "Data validation"; acceptText: "Apply" }
            ComboBox {
                id: type
                label: "Allowed values"
                menu: ContextMenu {
                    MenuItem { text: "Whole number" }
                    MenuItem { text: "Decimal number" }
                    MenuItem { text: "List" }
                    MenuItem { text: "Text length" }
                    MenuItem { text: "Date" }
                    MenuItem { text: "Time" }
                    MenuItem { text: "Custom formula" }
                    MenuItem { text: "Remove validation" }
                }
            }
            ComboBox {
                id: comparison
                label: "Condition"
                visible: editor.usesComparison
                menu: ContextMenu {
                    MenuItem { text: "Between" }
                    MenuItem { text: "Outside" }
                    MenuItem { text: "Equal to" }
                    MenuItem { text: "Not equal to" }
                    MenuItem { text: "Greater than" }
                    MenuItem { text: "At least" }
                    MenuItem { text: "Less than" }
                    MenuItem { text: "At most" }
                }
            }
            TextField {
                id: first
                width: parent.width
                visible: editor.kind !== "none"
                label: editor.kind === "list" ? "Comma-separated values or =range"
                     : editor.kind === "custom" ? "Formula" : editor.needsUpper ? "Minimum" : "Value"
                placeholderText: label
                inputMethodHints: Qt.ImhNoAutoUppercase
            }
            TextField { id: last; width: parent.width; label: "Maximum"; visible: editor.needsUpper }
            TextSwitch { id: allowBlank; text: "Allow blank cells"; visible: editor.kind !== "none"; checked: true }
        }
        VerticalScrollDecorator {}
    }
}
