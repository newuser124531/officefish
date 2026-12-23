import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property bool editing
    readonly property var fields: (office.document.details || {}).pdfFields || []
    readonly property var missing: fields.filter(function(field) { return field.required && field.empty && field.editable })
    property bool problemOnly: false
    signal selected(var field)
    signal moveFocus(string direction)
    Component.onCompleted: office.edit("pdfFields", [])

    Component {
        id: clearForm
        Dialog {
            canAccept: !office.busy
            onAccepted: page.finish("clear")
            DialogHeader { title: "Reset all form fields?"; acceptText: "Reset" }
        }
    }

    function finish(direction) {
        // The confirmation dialog pops first. This page pops when it is active again.
        if (status === PageStatus.Active) {
            pageStack.pop()
            moveFocus(direction)
        } else {
            pendingDirection = direction
        }
    }

    property string pendingDirection: ""
    onStatusChanged: if (status === PageStatus.Active && pendingDirection) {
        var direction = pendingDirection
        pendingDirection = ""
        finish(direction)
    }

    function nextRequired() {
        var current = office.document.pdfField || ({})
        var index = -1
        for (var field = 0; field < fields.length; ++field) {
            if (fields[field].id === current.id) {
                index = field
                break
            }
        }
        for (var offset = 1; offset <= fields.length; ++offset) {
            var candidate = fields[(index + offset) % fields.length]
            if (candidate.required && candidate.empty && candidate.editable) {
                pageStack.pop()
                selected(candidate)
                return
            }
        }
    }

    SilicaListView {
        anchors.fill: parent
        model: page.problemOnly ? page.fields.filter(function(field) { return field.empty || !!field.validation }) : page.fields
        header: Column {
            width: parent.width
            PageHeader { title: "PDF form fields" }
            ToolRow { title: "Previous field"; visible: page.editing; enabled: !office.busy; onClicked: page.finish("previous") }
            ToolRow { title: "Next field"; visible: page.editing; enabled: !office.busy; onClicked: page.finish("next") }
            ToolRow {
                title: "Next missing required field"
                visible: page.editing
                enabled: !office.busy && page.missing.length > 0
                onClicked: page.nextRequired()
            }
            ToolRow {
                title: "Show fields that need attention"
                selected: page.problemOnly
                detail: selected ? "On" : "Off"
                onClicked: page.problemOnly = !page.problemOnly
            }
            ToolRow {
                title: "Reset form fields"
                visible: page.editing
                enabled: !office.busy && page.fields.length > 0
                onClicked: pageStack.push(clearForm)
            }
        }
        delegate: ToolRow {
            title: modelData.name || "Form field"
            detail: modelData.validation || (modelData.empty ? "Required on page %1".arg(modelData.page + 1)
                                                            : "Page %1".arg(modelData.page + 1))
            onClicked: {
                var field = modelData
                pageStack.pop()
                page.selected(field)
            }
        }
        VerticalScrollDecorator {}
    }
}
