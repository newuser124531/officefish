import QtQuick 2.6

Column {
    id: menu
    property bool canCopy
    property bool canDelete
    property bool canPaste
    signal clipboardAction(string action)
    signal searchCommands()

    ToolRow { title: "Find a command"; onClicked: menu.searchCommands() }
    ToolRow { title: "Copy"; enabled: menu.canCopy; onClicked: menu.clipboardAction("copy") }
    ToolRow { title: "Cut"; enabled: menu.canCopy && menu.canDelete; onClicked: menu.clipboardAction("cut") }
    ToolRow { title: "Paste"; enabled: menu.canPaste; onClicked: menu.clipboardAction("paste") }
}
