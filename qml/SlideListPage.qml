import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property int currentSlide
    property bool pdf: false
    signal selected(int slideIndex)

    SilicaListView {
        id: list
        anchors.fill: parent
        model: office.document.pageCount || 0
        header: PageHeader { title: page.pdf ? "Page thumbnails" : "Slides" }
        currentIndex: page.currentSlide
        Component.onCompleted: positionViewAtIndex(page.currentSlide, ListView.Contain)
        delegate: BackgroundItem {
            width: list.width
            height: Theme.itemSizeHuge
            highlighted: down || index === page.currentSlide
            Accessible.name: page.pdf ? "Page %1".arg(index + 1) : "Slide %1".arg(index + 1)
            Accessible.role: Accessible.Button
            onClicked: {
                page.selected(index)
                pageStack.pop()
            }
            Component.onCompleted: office.requestThumbnail(index)

            Image {
                id: thumbnail
                anchors.left: parent.left
                anchors.leftMargin: Theme.horizontalPageMargin
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.margins: Theme.paddingSmall
                width: parent.width * 0.39
                fillMode: Image.PreserveAspectFit
                cache: false
                source: office.thumbnails[index] ? "image://officefish/" + office.thumbnails[index] : ""
            }
            Label {
                anchors.left: thumbnail.right
                anchors.leftMargin: Theme.paddingMedium
                anchors.verticalCenter: parent.verticalCenter
                text: page.pdf ? "Page %1".arg(index + 1)
                    : "Slide %1".arg(index + 1) + (((office.document.slides || [])[index] || {}).hidden ? " · Hidden" : "")
            }
        }
        VerticalScrollDecorator {}
    }
}
