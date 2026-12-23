import QtQuick 2.6
import Sailfish.Silica 1.0

SilicaListView {
    id: strip
    property var slides: []
    signal selected(int index)
    orientation: ListView.Horizontal
    clip: true
    height: visible && count ? Theme.itemSizeSmall * 1.1 : 0
    spacing: Theme.paddingSmall
    leftMargin: Theme.horizontalPageMargin
    rightMargin: Theme.horizontalPageMargin
    model: slides
    onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)

    delegate: BackgroundItem {
        id: entry
        readonly property string frame: office.thumbnails[index] || ""
        readonly property bool nearViewport: x + width >= strip.contentX - width && x <= strip.contentX + strip.width + width
        width: strip.height * 1.25
        height: strip.height
        enabled: !office.busy
        Accessible.name: modelData.hidden ? "Hidden slide %1".arg(index + 1) : "Slide %1".arg(index + 1)
        Accessible.role: Accessible.Button
        onClicked: strip.selected(index)
        Component.onCompleted: if (nearViewport) office.requestThumbnail(index)
        onNearViewportChanged: if (nearViewport && !frame) office.requestThumbnail(index)
        onFrameChanged: if (!frame && nearViewport) office.requestThumbnail(index)
        Rectangle {
            anchors.fill: parent
            color: Theme.rgba(Theme.primaryColor, 0.06)
            border.width: 2
            border.color: index === strip.currentIndex ? Theme.highlightColor : "transparent"
        }
        Image {
            anchors.fill: parent
            anchors.margins: Theme.paddingSmall
            fillMode: Image.PreserveAspectFit
            source: entry.frame ? "image://officefish/" + entry.frame : ""
            opacity: modelData.hidden ? 0.4 : 1
            cache: false
        }
        Label {
            anchors.left: parent.left
            anchors.leftMargin: Theme.paddingSmall
            anchors.bottom: parent.bottom
            text: String(index + 1)
            font.pixelSize: Theme.fontSizeExtraSmall
            color: Theme.primaryColor
            style: Text.Outline
            styleColor: "black"
        }
    }
}
