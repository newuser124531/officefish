import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: styles
    allowedOrientations: Orientation.All
    readonly property var document: office.document
    readonly property bool pdf: document.kind === "pdf"
    readonly property bool hasObject: pdf ? !!document.pdfDrawing : (document.drawings || []).length > 0

    function edit(command, args) {
        if (!office.busy && hasObject)
            office.edit(command, args)
    }

    function menu(title, values, command) {
        pageStack.push(choices, {title:title, choices:values,
            choose:function(value) { styles.edit(command, [value]) }})
    }

    function colour(title, command) {
        pageStack.push(colours, {title:title, resetText:"No colour",
            choose:function(value) { styles.edit(command, command === "setShapeOutline" ? [value, 0.35, 0] : [value]) }})
    }

    Component { id: moreFills; DrawingFillPage {} }
    Component { id: choices; ChoicePage {} }
    Component { id: colours; ColourPage {} }
    Component { id: measurement; MeasurementDialog {} }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: rows.height
        Column {
            id: rows
            width: parent.width
            PageHeader { title: "Object style and order" }
            ToolRow { title: "Fill colour"; enabled: styles.hasObject; onClicked: styles.colour(title, "setShapeFill") }
            ToolRow {
                title: "More fill options"
                enabled: styles.hasObject && !styles.pdf
                onClicked: pageStack.push(moreFills, {applyFill:function(fill) { styles.edit("setFill", ["shape", fill]) }})
            }
            ToolRow { title: "Outline colour"; enabled: styles.hasObject; onClicked: styles.colour(title, "setShapeOutline") }
            ToolRow {
                title: "Fill opacity"
                enabled: styles.hasObject
                onClicked: {
                    var dialog = pageStack.push(measurement, {title:title, firstLabel:"Opacity (%)",
                        initialFirst:100, maximum:100, minimum:0, integers:true})
                    dialog.applied.connect(function(value) { styles.edit("setShapeOpacity", [value]) })
                }
            }
            ToolRow {
                title: "Shadow"
                enabled: styles.hasObject
                onClicked: styles.menu(title, [
                    {label:"None", value:""}, {label:"Below", value:"b"}, {label:"Below left", value:"bl"},
                    {label:"Below right", value:"br"}, {label:"Centred", value:"ctr"}
                ], "setShapeShadow")
            }
            ToolRow {
                title: "Text direction"
                enabled: styles.hasObject
                onClicked: styles.menu(title, [
                    {label:"Horizontal", value:1}, {label:"Rotate down", value:3}, {label:"Rotate up", value:4}
                ], "setTextVert")
            }
            ToolRow {
                title: "Group or ungroup"
                enabled: styles.hasObject && !styles.pdf
                onClicked: styles.menu(title, [{label:"Group", value:true}, {label:"Ungroup", value:false}], "group")
            }
            ToolRow {
                title: "Drawing order"
                enabled: styles.hasObject
                onClicked: styles.menu(title, [
                    {label:"Bring to front", value:0}, {label:"Bring forward", value:1},
                    {label:"Send to back", value:2}, {label:"Send backward", value:3}
                ], "arrange")
            }
        }
        VerticalScrollDecorator {}
    }
}
