import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    readonly property var setup: (office.document.details || {}).pageSetup || ({})
    property bool populated: false
    property bool landscape: false

    function number(text) {
        return /^[0-9]+(?:[.,][0-9]+)?$/.test(text.trim()) ? Number(text.replace(",", ".")) : NaN
    }

    function populate() {
        if (populated || office.busy || !setup.width)
            return
        landscape = setup.landscape
        paperWidth.text = rounded(Math.min(setup.width, setup.height))
        paperHeight.text = rounded(Math.max(setup.width, setup.height))
        marginLeft.text = rounded(setup.left)
        marginRight.text = rounded(setup.right)
        marginTop.text = rounded(setup.top)
        marginBottom.text = rounded(setup.bottom)
        columns.text = String(setup.columns)
        columnGap.text = rounded(setup.columnGap || 0)
        populated = true
    }

    function rounded(value) { return String(Math.round(value * 100) / 100) }
    function choosePaper(width, height) {
        paperWidth.text = String(width)
        paperHeight.text = String(height)
    }

    function valid() {
        if (!populated || office.busy)
            return false
        var shortEdge = number(paperWidth.text)
        var longEdge = number(paperHeight.text)
        var width = landscape ? longEdge : shortEdge
        var height = landscape ? shortEdge : longEdge
        var columnCount = number(columns.text)
        return shortEdge >= 10 && longEdge >= shortEdge && longEdge <= 558.8
            && number(marginLeft.text) + number(marginRight.text) < width - 1
            && number(marginTop.text) + number(marginBottom.text) < height - 1
            && columnCount >= 1 && columnCount <= 12 && columnCount % 1 === 0
            && (columnCount <= 1 || (number(columnGap.text) >= 0
                && (columnCount - 1) * number(columnGap.text) + columnCount
                    < width - number(marginLeft.text) - number(marginRight.text)))
    }

    Component.onCompleted: office.edit("pageSetupDetails", [])
    Connections { target: office; onBusyChanged: page.populate() }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: fields.height + Theme.paddingLarge
        Column {
            id: fields
            width: parent.width
            PageHeader { title: "Page setup" }
            SectionTitle { text: "Current section" }
            Row {
                width: parent.width
                CompactButton { width: parent.width / 2; text: "Portrait"; primary: !page.landscape; onClicked: page.landscape = false }
                CompactButton { width: parent.width / 2; text: "Landscape"; primary: page.landscape; onClicked: page.landscape = true }
            }
            Row {
                width: parent.width
                CompactButton { width: parent.width / 2; text: "A4"; onClicked: page.choosePaper(210, 297) }
                CompactButton { width: parent.width / 2; text: "Letter"; onClicked: page.choosePaper(215.9, 279.4) }
            }
            TextField { id: paperWidth; width: parent.width; label: "Short edge (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
            TextField { id: paperHeight; width: parent.width; label: "Long edge (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
            SectionTitle { text: "Margins" }
            Row {
                width: parent.width
                CompactButton { width: parent.width / 2; text: "25.4 mm"; onClicked: marginLeft.text = marginRight.text = marginTop.text = marginBottom.text = "25.4" }
                CompactButton { width: parent.width / 2; text: "12.7 mm"; onClicked: marginLeft.text = marginRight.text = marginTop.text = marginBottom.text = "12.7" }
            }
            Row {
                width: parent.width
                TextField { id: marginLeft; width: parent.width / 2; label: "Left (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
                TextField { id: marginRight; width: parent.width / 2; label: "Right (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
            }
            Row {
                width: parent.width
                TextField { id: marginTop; width: parent.width / 2; label: "Top (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
                TextField { id: marginBottom; width: parent.width / 2; label: "Bottom (mm)"; inputMethodHints: Qt.ImhFormattedNumbersOnly }
            }
            TextField { id: columns; width: parent.width; label: "Columns"; inputMethodHints: Qt.ImhDigitsOnly }
            TextField {
                id: columnGap
                width: parent.width
                visible: page.number(columns.text) > 1
                label: "Space between columns (mm)"
                inputMethodHints: Qt.ImhFormattedNumbersOnly
            }
            Button {
                anchors.horizontalCenter: parent.horizontalCenter
                text: "Apply to section"
                enabled: page.valid()
                onClicked: {
                    Qt.inputMethod.hide()
                    var values = {landscape: page.landscape,
                        width: page.number(paperWidth.text), height: page.number(paperHeight.text),
                        left: page.number(marginLeft.text), right: page.number(marginRight.text),
                        top: page.number(marginTop.text), bottom: page.number(marginBottom.text)}
                    if (page.number(columns.text) !== page.setup.columns
                            || Math.abs(page.number(columnGap.text) - page.setup.columnGap) > 0.01) {
                        values.columns = page.number(columns.text)
                        values.columnGap = values.columns === 1 ? 0 : page.number(columnGap.text)
                    }
                    office.edit("setPageSetup", [values])
                    pageStack.pop()
                }
            }
        }
        VerticalScrollDecorator {}
    }
}
