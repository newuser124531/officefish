import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: tools
    allowedOrientations: Orientation.All
    readonly property var chart: office.document.chart || ({})
    readonly property var smartArt: (office.document.details || {}).smartArt || []
    readonly property bool workbook: office.document.kind === "sheet"
    readonly property bool selectedChart: chart.type !== undefined
    property int slideIndex: -1
    property var drawConnector

    function choose(kind, labels, values, callback) {
        pageStack.push(picker, {title:kind, choices:labels.map(function(label, index) {
            return {label:label, value:values[index]}
        }), choose:callback})
    }

    function chartType(command) {
        var groups = [
            ["Column", [["Column", "barNormal"], ["Stacked column", "barStacked"], ["100% stacked column", "barStackedPer"], ["3D column", "barNormal3d"]]],
            ["Bar", [["Bar", "hBarNormal"], ["Stacked bar", "hBarStacked"], ["100% stacked bar", "hBarStackedPer"], ["3D bar", "hBarNormal3d"]]],
            ["Line", [["Line", "lineNormal"], ["Line with markers", "lineNormalMarker"], ["Stacked line", "lineStacked"], ["100% stacked line", "lineStackedPer"]]],
            ["Area", [["Area", "areaNormal"], ["Stacked area", "areaStacked"], ["100% stacked area", "areaStackedPer"]]],
            ["Circular", [["Pie", "pie"], ["3D pie", "pie3d"], ["Doughnut", "doughnut"], ["Radar", "radar"], ["Filled radar", "radarFilled"]]],
            ["Scatter", [["Scatter", "scatter"], ["Straight lines", "scatterLineMarker"], ["Smooth lines", "scatterSmoothMarker"]]],
            ["Combination", [["Column and line", "comboBarLine"], ["Column and line, secondary axis", "comboBarLineSecondary"], ["Area and bar", "comboAreaBar"]]]
        ]
        var choices = []
        groups.forEach(function(group) {
            group[1].forEach(function(chart) {
                choices.push({label:chart[0], value:chart[1], group:group[0]})
            })
        })
        pageStack.push(picker, {title:"Chart type", searchable:true, choices:choices, choose:function(type) {
            office.edit(command === "insertChartByName" ? "insertOfficeFishChart" : "changeOfficeFishChart", [type])
        }})
    }

    Component.onCompleted: {
        if (!smartArt.length)
            office.edit("smartArtLayouts", [])
    }

    Component { id: picker; ChoicePage {} }
    Component { id: chartSettings; ChartSettingsPage {} }
    Component { id: styles; DrawingStylePage {} }
    Component {
        id: titles
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy && tools.selectedChart
            onAccepted: office.edit("setChartTitles", [name.text, horizontal.text, vertical.text])
            Column {
                width: parent.width
                DialogHeader { title: "Chart labels"; acceptText: "Save labels" }
                TextField { id: name; width: parent.width; label: "Chart title"; text: tools.chart.titleText || "" }
                TextField { id: horizontal; width: parent.width; label: "Horizontal axis"; text: tools.chart.horizontalTitle || "" }
                TextField { id: vertical; width: parent.width; label: "Vertical axis"; text: tools.chart.verticalTitle || "" }
            }
        }
    }
    Component {
        id: dataRange
        Dialog {
            allowedOrientations: Orientation.All
            canAccept: !office.busy && tools.selectedChart && !!address.text.trim()
            onAccepted: office.edit("setChartRange", [address.text.trim()])
            Column {
                width: parent.width
                DialogHeader { title: "Chart data range"; acceptText: "Set range" }
                TextField {
                    id: address
                    width: parent.width
                    label: "Worksheet range"
                    placeholderText: "Sheet1!A1:B6"
                    text: tools.chart.range || ""
                    inputMethodHints: Qt.ImhNoAutoUppercase
                }
            }
        }
    }
    Component {
        id: embeddedData
        Dialog {
            allowedOrientations: Orientation.All
            readonly property var details: office.document.details || ({})
            canAccept: !office.busy && tools.selectedChart && !!values.text.trim()
            Component.onCompleted: office.edit("chartTable", [])
            onAccepted: office.edit("setChartTable", [values.text])
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: fields.height
                Column {
                    id: fields
                    width: parent.width
                    DialogHeader { title: "Chart data"; acceptText: "Save data" }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        wrapMode: Text.WordWrap
                        text: "The first row names the series. Use tabs between columns and put one category on each line."
                    }
                    TextArea {
                        id: values
                        width: parent.width
                        text: details.chartTable || ""
                        label: "Tab-separated values"
                        inputMethodHints: Qt.ImhNoAutoUppercase
                    }
                    ToolRow {
                        title: "Insert tab"
                        onClicked: {
                            var cursor = values.cursorPosition
                            values.text = values.text.slice(0, cursor) + "\t" + values.text.slice(cursor)
                            values.cursorPosition = cursor + 1
                        }
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }
    SilicaFlickable {
        anchors.fill: parent
        contentHeight: controls.height
        Column {
            id: controls
            width: parent.width
            enabled: !office.busy
            PageHeader { title: "Shapes and charts" }
            ToolRow {
                title: "Insert shape"
                onClicked: tools.choose(title, ["Rectangle", "Rounded rectangle", "Ellipse", "Triangle",
                    "Arrow", "Text box"],
                    ["rect", "roundRect", "ellipse", "triangle", "rightArrow", "textRect"],
                    function(preset) { office.edit("insertShape", [preset, tools.slideIndex]) })
            }
            ToolRow {
                title: "Draw a line"
                enabled: !!tools.drawConnector
                onClicked: {
                    var start = tools.drawConnector
                    pageStack.pop()
                    start("line")
                }
            }
            ToolRow {
                title: "Draw an elbow connector"
                enabled: !!tools.drawConnector
                onClicked: {
                    var start = tools.drawConnector
                    pageStack.pop()
                    start("bentConnector3")
                }
            }
            ToolRow {
                title: "Insert SmartArt"
                enabled: tools.smartArt.length > 0
                onClicked: pageStack.push(picker, {title:"SmartArt", searchable:true,
                    choices:tools.smartArt.map(function(layout, index) { return {label:layout.label, value:index} }),
                    choose:function(index) { office.edit("insertOfficeFishSmartArt", [index]) }})
            }
            ToolRow {
                title: "Insert chart"
                detail: tools.workbook ? "Uses the selected cell range" : ""
                onClicked: tools.chartType("insertChartByName")
            }
            ToolRow { title: "Change chart type"; enabled: tools.selectedChart; onClicked: tools.chartType("changeChartByName") }
            ToolRow { title: "Object style and order"; visible: (office.document.drawings || []).length > 0; onClicked: pageStack.push(styles) }
            ToolRow { title: "Chart appearance"; enabled: tools.selectedChart; onClicked: pageStack.push(chartSettings) }
            ToolRow { title: "Chart labels"; enabled: tools.selectedChart; onClicked: pageStack.push(titles) }
            ToolRow { title: "Data range"; visible: tools.workbook; enabled: tools.selectedChart; onClicked: pageStack.push(dataRange) }
            ToolRow { title: "Edit chart data"; visible: !tools.workbook; enabled: tools.selectedChart; onClicked: pageStack.push(embeddedData) }
        }
        VerticalScrollDecorator {}
    }
}
