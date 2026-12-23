import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    allowedOrientations: Orientation.All
    SilicaListView {
        anchors.fill: parent
        model: office.licenceFiles()
        header: PageHeader { title: "Licences and credits" }
        delegate: ToolRow {
            width: ListView.view.width
            title: modelData
            onClicked: pageStack.push(noticePage, {name:modelData})
        }
        VerticalScrollDecorator {}
    }

    Component {
        id: noticePage
        Page {
            id: notice
            allowedOrientations: Orientation.All
            property string name
            SilicaFlickable {
                anchors.fill: parent
                contentHeight: body.height + Theme.paddingLarge
                Column {
                    id: body
                    width: parent.width
                    PageHeader { title: notice.name.split("/").pop() }
                    Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        wrapMode: Text.Wrap
                        textFormat: Text.PlainText
                        text: office.licenceText(notice.name)
                    }
                }
                VerticalScrollDecorator {}
            }
        }
    }
}
