import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property int currentSlide
    signal selected(int slideIndex)

    SilicaListView {
        id: list
        anchors.fill: parent
        model: office.document.pageCount || 0
        header: PageHeader { title: "Slides" }
        currentIndex: page.currentSlide
        Component.onCompleted: positionViewAtIndex(page.currentSlide, ListView.Contain)
        delegate: BackgroundItem {
            width: list.width
            height: Theme.itemSizeHuge
            highlighted: down || index === page.currentSlide
            Accessible.name: "Slide " + (index + 1)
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
                text: "Slide " + (index + 1)
            }
        }
        VerticalScrollDecorator {}
    }
}
