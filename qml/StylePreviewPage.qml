import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: picker
    allowedOrientations: Orientation.All
    property bool cells: false
    property bool allowDefault: false
    readonly property var styles: (office.document.details || {}).stylePreviews || []
    signal selectedStyle(string name, string styleId)
    Component.onCompleted: office.edit("stylePreviews", [])

    function choose(name, styleId) {
        pageStack.pop()
        selectedStyle(name, styleId)
    }

    SilicaListView {
        anchors.fill: parent
        clip: true
        model: picker.styles
        header: Column {
            width: parent.width
            PageHeader { title: picker.cells ? "Cell styles" : "Table styles" }
            ToolRow {
                title: "Use document default"
                visible: picker.allowDefault
                onClicked: picker.choose(title, "")
            }
        }
        delegate: BackgroundItem {
            id: row
            width: ListView.view.width
            height: picker.cells ? Theme.itemSizeMedium : Theme.itemSizeLarge
            readonly property int tile: -1 - index
            readonly property string frame: office.thumbnails[tile] || ""
            Accessible.role: Accessible.Button
            Accessible.name: modelData.name
            onClicked: picker.choose(modelData.name, modelData.id)
            Component.onCompleted: office.requestThumbnail(tile)
            Image {
                id: sample
                anchors.left: parent.left
                anchors.leftMargin: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * 0.39
                height: parent.height - 2 * Theme.paddingSmall
                fillMode: Image.PreserveAspectFit
                cache: false
                source: row.frame ? "image://officefish/" + row.frame : ""
            }
            Label {
                anchors.left: sample.right
                anchors.leftMargin: Theme.paddingMedium
                anchors.right: parent.right
                anchors.rightMargin: Theme.horizontalPageMargin
                anchors.verticalCenter: parent.verticalCenter
                text: modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
            }
        }
        VerticalScrollDecorator {}
    }
}
