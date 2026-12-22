import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property string folder
    signal selected(string path)

    SilicaListView {
        id: list
        anchors.fill: parent
        model: office.folders(page.folder)
        header: Column {
            width: parent.width
            PageHeader { title: "Choose folder" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                text: page.folder
                elide: Text.ElideLeft
                textFormat: Text.PlainText
                color: Theme.secondaryColor
            }
            ToolRow {
                title: "Use this folder"
                onClicked: {
                    page.selected(page.folder)
                    pageStack.pop()
                }
            }
            ToolRow {
                title: "Parent folder"
                enabled: office.parentFolder(page.folder) !== page.folder
                onClicked: page.folder = office.parentFolder(page.folder)
            }
        }
        delegate: ToolRow {
            width: list.width
            title: modelData.name
            onClicked: page.folder = modelData.path
        }
        VerticalScrollDecorator {}
    }
}
