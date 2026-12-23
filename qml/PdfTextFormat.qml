import QtQuick 2.6
import Sailfish.Silica 1.0

SilicaFlickable {
    id: panel
    implicitHeight: options.height + Theme.paddingLarge
    contentHeight: implicitHeight
    clip: true
    readonly property var format: office.document.formatting || ({})

    function apply(command, value) {
        if (!office.busy)
            office.edit("pdfTextStyle", [command, value])
    }

    Component.onCompleted: office.edit("formatDetails", [])

    Column {
        id: options
        width: parent.width
        enabled: !!office.document.pdfTextBox && !office.busy
        Repeater {
            model: [{name:"Bold", key:"Bold"}, {name:"Italic", key:"Italic"}, {name:"Underline", key:"Underline"}]
            ToolRow {
                title: modelData.name
                selected: !!panel.format[modelData.key]
                detail: selected ? "On" : "Off"
                onClicked: panel.apply("set" + modelData.key, !selected)
            }
        }
        ToolRow {
            title: "Font family"
            detail: panel.format.FontName || ""
            enabled: ((office.document.details || {}).fonts || []).length > 0
            onClicked: pageStack.push(fontsPage, {title:title, choices:office.document.details.fonts,
                currentValue:panel.format.FontName, searchable:true,
                choose:function(value) { panel.apply("setFontName", value) }})
        }
        ToolRow {
            title: "Font size"
            detail: panel.format.FontSize ? panel.format.FontSize + " pt" : ""
            onClicked: {
                var change = pageStack.push(sizeDialog, {title:title, firstLabel:"Size (pt)", initialFirst:panel.format.FontSize || 12,
                    minimum:8, maximum:96})
                change.applied.connect(function(value) { panel.apply("setFontSize", value) })
            }
        }
        ToolRow {
            title: "Text colour"
            detail: panel.format.Color ? "#" + panel.format.Color : "Automatic"
            onClicked: pageStack.push(colourPicker, {title:title, currentValue:panel.format.Color || "", resetText:"Automatic",
                choose:function(value) { panel.apply("setTextColor", value) }})
        }
    }
    Component { id: fontsPage; ChoicePage {} }
    Component { id: sizeDialog; MeasurementDialog {} }
    Component { id: colourPicker; ColourPage {} }
    VerticalScrollDecorator {}
}
