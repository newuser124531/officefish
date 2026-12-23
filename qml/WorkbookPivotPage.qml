import QtQuick 2.6
import Sailfish.Silica 1.0

Dialog {
    id: editor
    allowedOrientations: Orientation.All
    property var columns: []
    readonly property var labels: ["None"].concat(columns)
    canAccept: !office.busy && columns.length > 0 && value.currentIndex >= 0
        && (row.currentIndex === 0 || row.currentIndex !== column.currentIndex)
    onAccepted: office.edit("officeFishPivot", [{
        row:row.currentIndex - 1, column:column.currentIndex - 1, value:value.currentIndex
    }])

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height
        Column {
            id: fields
            width: parent.width
            DialogHeader { title: "Pivot table"; acceptText: "Create on new sheet" }
            ComboBox {
                id: row
                label: "Rows"
                currentIndex: editor.columns.length > 1 ? 1 : 0
                menu: ContextMenu {
                    Repeater { model: editor.labels; MenuItem { text: modelData || "(Empty heading)" } }
                }
            }
            ComboBox {
                id: column
                label: "Columns"
                menu: ContextMenu {
                    Repeater { model: editor.labels; MenuItem { text: modelData || "(Empty heading)" } }
                }
            }
            ComboBox {
                id: value
                label: "Values"
                currentIndex: Math.max(0, editor.columns.length - 1)
                menu: ContextMenu {
                    Repeater { model: editor.columns; MenuItem { text: modelData || "(Empty heading)" } }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
