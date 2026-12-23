import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: settings
    allowedOrientations: Orientation.All
    readonly property var chart: office.document.chart || ({})
    readonly property var layout: chart.layout || ({})
    readonly property var valueAxis: chart.valueAxis || ({})
    readonly property var categoryAxis: chart.categoryAxis || ({})
    readonly property bool selected: chart.type !== undefined
    Component { id: picker; ChoicePage {} }
    Component { id: previews; StylePreviewPage {} }

    function layoutChoice(title, field, labels, values) {
        pageStack.push(picker, {
            title:title, currentValue:layout[field],
            choices:labels.map(function(label, index) { return {label:label, value:values[index]} }),
            choose:function(value) {
                var change = {}
                change[field] = value
                office.edit("setChartLayout", [change])
            }
        })
    }

    function axisChoice(title, axis, field, labels, values) {
        pageStack.push(picker, {
            title:title,
            currentValue:(axis === "value" ? valueAxis : categoryAxis)[field],
            choices:labels.map(function(label, index) { return {label:label, value:values[index]} }),
            choose:function(value) {
                var change = {}
                change[field] = value
                office.edit("setChartAxis", [axis, change])
            }
        })
    }

    Component {
        id: bounds
        Dialog {
            allowedOrientations: Orientation.All
            property bool validMinimum: !minimum.text.trim() || isFinite(Number(minimum.text))
            property bool validMaximum: !maximum.text.trim() || isFinite(Number(maximum.text))
            canAccept: !office.busy && settings.selected && validMinimum && validMaximum
                && (!minimum.text.trim() || !maximum.text.trim() || Number(minimum.text) < Number(maximum.text))
            onAccepted: office.edit("setChartAxis", ["value", {
                min:minimum.text.trim() ? Number(minimum.text) : null,
                max:maximum.text.trim() ? Number(maximum.text) : null
            }])
            Column {
                width: parent.width
                DialogHeader { title: "Value axis bounds"; acceptText: "Apply" }
                TextField {
                    id: minimum
                    width: parent.width
                    label: "Minimum"
                    placeholderText: "Automatic"
                    text: settings.valueAxis.min != null ? String(settings.valueAxis.min) : ""
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                }
                TextField {
                    id: maximum
                    width: parent.width
                    label: "Maximum"
                    placeholderText: "Automatic"
                    text: settings.valueAxis.max != null ? String(settings.valueAxis.max) : ""
                    inputMethodHints: Qt.ImhFormattedNumbersOnly
                }
            }
        }
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: rows.height
        clip: true
        Column {
            id: rows
            width: parent.width
            enabled: settings.selected && !office.busy
            PageHeader { title: "Chart appearance" }
            ToolRow {
                title: "Chart style"
                enabled: settings.chart.styles > 0
                onClicked: pageStack.push(previews, {previewKind:"chartStyles", heading:title})
                    .selectedStyle.connect(function(name, style) { office.edit("setChartStyle", [Number(style)]) })
            }
            ToolRow {
                title: "Legend"
                onClicked: settings.layoutChoice(title, "legend", ["None", "Left", "Top", "Right", "Bottom"], [0, 1, 2, 3, 4])
            }
            ToolRow {
                title: "Data labels"
                onClicked: settings.layoutChoice(title, "dataLabels", ["None", "Best fit", "Centre", "Inside end", "Outside end"], [0, 2, 3, 5, 7])
            }
            Repeater {
                model: [{label:"Horizontal gridlines", key:"horizontalGridlines"}, {label:"Vertical gridlines", key:"verticalGridlines"}]
                ToolRow {
                    title: modelData.label
                    visible: settings.layout[modelData.key] != null
                    onClicked: settings.layoutChoice(title, modelData.key, ["None", "Major", "Minor", "Major and minor"], [0, 1, 2, 3])
                }
            }
            SectionTitle { text: "Axes"; visible: settings.chart.axes === true }
            ToolRow { title: "Value axis bounds"; visible: !!settings.chart.valueAxis; onClicked: pageStack.push(bounds) }
            ToolRow {
                title: "Display units"
                visible: settings.valueAxis.units != null
                onClicked: settings.axisChoice(title, "value", "units", ["None", "Hundreds", "Thousands", "Millions", "Billions"], [0, 8, 6, 3, 1])
            }
            Repeater {
                model: [{label:"Value axis ticks", axis:"value"}, {label:"Category axis ticks", axis:"category"}]
                ToolRow {
                    title: modelData.label
                    visible: modelData.axis === "value" ? !!settings.chart.valueAxis : !!settings.chart.categoryAxis
                    onClicked: settings.axisChoice(title, modelData.axis, "majorTicks", ["None", "Cross", "Inside", "Outside"], [2, 0, 1, 3])
                }
            }
            ToolRow {
                title: "Category axis order"
                visible: !!settings.chart.categoryAxis
                onClicked: settings.axisChoice(title, "category", "reverse", ["Normal", "Reverse"], [false, true])
            }
            ToolRow {
                title: "Switch rows and columns"
                visible: !!settings.chart.dataInCells
                onClicked: office.edit("switchChartRowCol", [])
            }
        }
        VerticalScrollDecorator {}
    }
}
