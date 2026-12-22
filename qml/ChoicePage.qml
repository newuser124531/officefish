import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: picker
    allowedOrientations: Orientation.All
    property string title
    property var choices: []
    property var currentValue
    property bool searchable: false
    property var choose
    property string query: ""

    function filtered(query) {
        var term = query.trim().toLowerCase()
        return choices.filter(function(item) {
            return !term || String(item.label || item).toLowerCase().indexOf(term) !== -1
        })
    }

    SilicaListView {
        anchors.fill: parent
        clip: true
        model: picker.filtered(picker.query)
        header: Column {
            width: parent.width
            PageHeader { title: picker.title }
            TextField {
                id: search
                width: parent.width
                height: visible ? implicitHeight : 0
                visible: picker.searchable
                label: "Filter options"
                placeholderText: label
                softwareInputPanelEnabled: true
                onTextChanged: picker.query = text
            }
        }
        delegate: ToolRow {
            width: ListView.view.width
            readonly property var choice: modelData.value === undefined ? modelData : modelData.value
            title: String(modelData.label || modelData)
            selected: choice === picker.currentValue
            detail: selected ? "Current" : (modelData.detail || "")
            enabled: !office.busy
            onClicked: {
                Qt.inputMethod.hide()
                pageStack.pop()
                picker.choose(choice)
            }
        }
        VerticalScrollDecorator {}
    }
}
