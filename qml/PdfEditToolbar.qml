import QtQuick 2.6
import Sailfish.Silica 1.0

Column {
    id: toolbar
    spacing: Theme.paddingSmall / 2
    property bool ready
    property bool canUndo
    property bool textBox
    property bool textSelected
    property bool canRedo
    property string inkMode
    signal action(string name)

    Repeater {
        model: [
            [{name:"Text", id:"text"}, {name:"Sign", id:"sign"}, {name:"Pen", id:"draw"}, {name:"Eraser", id:"erase"}],
            toolbar.textSelected
                ? [{name:"Highlight", id:"highlight"}, {name:"Underline", id:"underline"}, {name:"Strikeout", id:"strikeout"}, {name:"Style", id:"tools"}]
                : [{name:"Forms", id:"forms"}, {name:"Pages", id:"pages"}, {name:"Objects", id:"objects"}, {name:toolbar.textBox ? "Format" : "Ink style", id:toolbar.textBox ? "format" : "tools"}],
            [{name:"Undo", id:"undo"}, {name:"Redo", id:"redo"}]
        ]
        delegate: Row {
            id: group
            width: toolbar.width
            height: Theme.itemSizeExtraSmall
            property var actions: modelData
            Repeater {
                model: group.actions
                delegate: CompactButton {
                    width: group.width / group.actions.length
                    height: group.height
                    text: modelData.name
                    primary: toolbar.inkMode === modelData.id
                    enabled: toolbar.ready && (modelData.id !== "undo" || toolbar.canUndo)
                        && (modelData.id !== "redo" || toolbar.canRedo)
                    Accessible.name: modelData.id === "sign" ? "Draw a signature" : modelData.name
                    onClicked: toolbar.action(modelData.id)
                }
            }
        }
    }
}
