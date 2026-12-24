import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: finder
    allowedOrientations: Orientation.All
    property var commands: []

    Column {
        id: searchHeader
        width: parent.width
        PageHeader { title: "Find a command" }
        TextField {
            id: query
            width: parent.width
            label: "Search commands"
            placeholderText: label
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            softwareInputPanelEnabled: true
        }
    }

    SilicaListView {
        anchors.top: searchHeader.bottom
        anchors.bottom: parent.bottom
        width: parent.width
        clip: true
        model: {
            var words = query.text.toLowerCase().trim().split(/\s+/)
            return finder.commands.filter(function(command) {
                var name = (command.name + " " + command.area + " " + (command.keywords || "")).toLowerCase()
                return words.every(function(word) { return name.indexOf(word) >= 0 })
            })
        }
        delegate: ToolRow {
            width: ListView.view.width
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
        Label {
            anchors.top: parent.top
            x: Theme.horizontalPageMargin
            visible: parent.count === 0
            text: "No matching commands"
            color: Theme.secondaryColor
        }
        VerticalScrollDecorator {}
    }
}
