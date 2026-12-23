import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: design
    allowedOrientations: Orientation.All
    property var editSlide
    readonly property var details: office.document.details || ({})
    readonly property var schemes: details.colourSchemes || ({})
    readonly property var size: details.slideSize || ({})

    Component.onCompleted: office.edit("slideDesign", [])

    Component { id: choices; ChoicePage {} }
    Component { id: previews; StylePreviewPage {} }
    Component { id: fill; DrawingFillPage {} }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: rows.height
        Column {
            id: rows
            width: parent.width
            PageHeader { title: "Slide design" }
            ToolRow {
                title: "Choose design"
                enabled: !office.busy
                onClicked: pageStack.push(previews, {previewKind:"themes", heading:title})
                    .selectedStyle.connect(function(name, style) { design.editSlide("setTheme", [Number(style)]) })
            }
            ToolRow {
                title: "Slide size"
                detail: design.size.width ? "%1 × %2 mm".arg(Math.round(design.size.width)).arg(Math.round(design.size.height)) : ""
                enabled: !office.busy
                onClicked: pageStack.push(choices, {title:title, choices:[
                    {label:"Widescreen (16:9)", value:true}, {label:"Standard (4:3)", value:false}
                ], choose:function(value) { design.editSlide("setSlideSize", [value]) }})
            }
            ToolRow {
                title: "Theme colours"
                enabled: !office.busy && (design.schemes.schemes || []).length > 0
                onClicked: pageStack.push(choices, {
                    title:title,
                    currentValue:design.schemes.current,
                    choices:design.schemes.schemes.map(function(scheme, index) {
                        return {label:scheme.name || "Colour scheme %1".arg(index + 1), value:index}
                    }),
                    choose:function(value) { design.editSlide("setColorScheme", [value]) }
                })
            }
            ToolRow {
                title: "Slide background"
                enabled: !office.busy
                onClicked: pageStack.push(fill, {target:"slide", applyFill:function(value) {
                    design.editSlide("setFill", ["slide", value])
                }})
            }
        }
        VerticalScrollDecorator {}
    }
}
