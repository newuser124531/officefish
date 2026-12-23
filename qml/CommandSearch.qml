import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: finder
    allowedOrientations: Orientation.All
    property var commands: []

    SilicaListView {
        anchors.fill: parent
        clip: true
        model: finder.commands.filter(function(command) {
            var words = query.text.toLowerCase().trim().split(/\s+/)
            var name = (command.name + " " + command.area).toLowerCase()
            return words.every(function(word) { return name.indexOf(word) >= 0 })
        })
        header: Column {
            width: parent.width
            PageHeader { title: "Find a command" }
            TextField {
                id: query
                width: parent.width
                label: "Search commands"
                placeholderText: label
                inputMethodHints: Qt.ImhNoAutoUppercase
                softwareInputPanelEnabled: true
            }
        }
        delegate: ToolRow {
            title: modelData.name
            detail: modelData.ready ? modelData.area : modelData.reason
            enabled: modelData.ready && !office.busy
            onClicked: {
                var action = modelData.run
                Qt.inputMethod.hide()
                pageStack.pop()
                action()
            }
        }
        VerticalScrollDecorator {}
    }
}
