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
        var matches = [], group = ""
        choices.forEach(function(item) {
            if (term && String(item.label || item).toLowerCase().indexOf(term) < 0)
                return
            if (item.group && item.group !== group) {
                group = item.group
                matches.push({section:group})
            }
            matches.push(item)
        })
        return matches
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
        delegate: Loader {
            width: ListView.view.width
            property var option: modelData
            sourceComponent: option.section ? section : row
            Component {
                id: section
                SectionTitle { text: option.section }
            }
            Component {
                id: row
                ToolRow {
                    readonly property var choice: option.value === undefined ? option : option.value
                    title: String(option.label || option)
                    selected: choice === picker.currentValue
                    detail: selected ? "Current" : (option.detail || "")
                    enabled: !office.busy
                    onClicked: {
                        Qt.inputMethod.hide()
                        pageStack.pop()
                        picker.choose(choice)
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
