import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: rail
    width: parent.width
    height: visible ? Theme.itemSizeSmall : 0
    property int index: 0
    property int count: 0
    property int zoomPercent: 100
    property bool scrolling
    property bool ready
    signal navigate(int index)
    signal jump()
    signal chooseMode()
    signal zoomAction(string action)

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.primaryColor, 0.075)
    }

    Row {
        x: Theme.paddingSmall
        width: parent.width - 2 * x
        height: parent.height

        CompactButton {
            id: previousButton
            objectName: "previousPage"
            height: parent.height
            width: Theme.itemSizeExtraSmall * 0.8
            text: "‹"
            labelSize: Theme.fontSizeHuge
            Accessible.name: "Previous page"
            enabled: rail.ready && rail.index > 0
            onClicked: rail.navigate(rail.index - 1)
        }
        CompactButton {
            objectName: "jumpToPage"
            height: parent.height
            width: Math.max(0, parent.width - previousButton.width - nextButton.width
                              - modeButton.width - zoomButton.width)
            small: true
            text: "Page " + (rail.index + 1) + "/" + rail.count
            Accessible.name: "Go to page. " + text
            enabled: rail.ready
            onClicked: rail.jump()
        }
        CompactButton {
            id: nextButton
            objectName: "nextPage"
            height: parent.height
            width: Theme.itemSizeExtraSmall * 0.8
            text: "›"
            labelSize: Theme.fontSizeHuge
            Accessible.name: "Next page"
            enabled: rail.ready && rail.index + 1 < rail.count
            onClicked: rail.navigate(rail.index + 1)
        }
        CompactButton {
            id: modeButton
            objectName: "pageMode"
            height: parent.height
            width: Math.max(Theme.itemSizeSmall, Math.min(parent.width * 0.3, implicitWidth))
            small: true
            primary: true
            text: rail.scrolling ? "Scroll ▾" : "Pages ▾"
            Accessible.name: rail.scrolling ? "Reading mode, continuous scrolling" : "Reading mode, page by page"
            enabled: rail.ready
            onClicked: rail.chooseMode()
        }
        CompactButton {
            id: zoomButton
            objectName: "zoomOptions"
            height: parent.height
            width: Math.min(parent.width * 0.25, implicitWidth)
            small: true
            text: rail.zoomPercent + "% ▾"
            Accessible.name: "Zoom. " + rail.zoomPercent + " percent"
            enabled: rail.ready
            onClicked: zoomMenu.open(zoomButton)
        }
    }

    ContextMenu {
        id: zoomMenu
        MenuItem { text: "Zoom in"; onClicked: rail.zoomAction("in") }
        MenuItem { text: "Zoom out"; onClicked: rail.zoomAction("out") }
        MenuItem { text: "Reset zoom"; onClicked: rail.zoomAction("reset") }
        MenuItem { text: "Fit to page"; onClicked: rail.zoomAction("page") }
    }
}
