import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property var details: ({})
    onStatusChanged: if (status === PageStatus.Active) details = office.fileDetails()
    Component.onCompleted: details = office.fileDetails()

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: rows.height + Theme.paddingMedium
        Column {
            id: rows
            width: parent.width
            PageHeader { title: "Document details" }
            DetailItem { label: "File"; value: office.document.name || "" }
            DetailItem { label: "Format"; value: (office.document.format || "").toUpperCase() }
            DetailItem { label: "File size"; value: "%1 KiB".arg(Number(page.details.sizeKiB || 0).toFixed(1)) }
            DetailItem {
                label: office.document.kind === "slide" ? "Slides" : "Pages"
                value: String(office.document.pageCount || 0)
                visible: office.document.pageCount > 0 && office.document.kind !== "sheet"
            }
            DetailItem {
                label: "Worksheets"
                value: String((office.document.sheets || []).length)
                visible: office.document.kind === "sheet" && !office.document.delimited
            }
            SectionTitle { text: "Performance" }
            DetailItem { label: "Open time"; value: "%1 ms".arg(page.details.openMs || 0) }
            DetailItem { label: "Last rendered tile"; value: "%1 ms".arg(page.details.tileMs); visible: page.details.tileMs >= 0 }
            DetailItem { label: "Cached tiles"; value: String(page.details.tiles || 0) }
            DetailItem {
                label: "App memory"
                value: "%1 MiB".arg(Math.round(page.details.memoryKiB / 1024))
                visible: page.details.memoryKiB >= 0
            }
        }
        VerticalScrollDecorator {}
    }
}
