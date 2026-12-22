import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: rail
    width: parent.width
    height: visible ? Theme.itemSizeExtraSmall : 0
    property int index: 0
    property int count: 0
    property int zoomPercent: 100
    property bool scrolling
    property bool ready
    signal navigate(int index)
    signal jump()
    signal changeMode(bool continuous)
    signal zoomAction(string action)

    function showModeMenu() { modeMenu.open(modeButton) }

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
            width: Theme.itemSizeExtraSmall * 0.8
            text: "‹"
            labelSize: Theme.fontSizeHuge
            Accessible.name: "Previous page"
            enabled: rail.ready && rail.index > 0
            onClicked: rail.navigate(rail.index - 1)
        }
        CompactButton {
            objectName: "jumpToPage"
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
            width: Math.min(parent.width * 0.24, implicitWidth)
            small: true
            text: rail.scrolling ? "Scroll ▾" : "Page ▾"
            Accessible.name: "Page navigation. " + text
            enabled: rail.ready
            onClicked: rail.showModeMenu()
        }
        CompactButton {
            id: zoomButton
            objectName: "zoomOptions"
            width: Math.min(parent.width * 0.25, implicitWidth)
            small: true
            text: rail.zoomPercent + "% ▾"
            Accessible.name: "Zoom. " + rail.zoomPercent + " percent"
            enabled: rail.ready
            onClicked: zoomMenu.open(zoomButton)
        }
    }

    ContextMenu {
        id: modeMenu
        MenuItem { text: "Scroll"; onClicked: rail.changeMode(true) }
        MenuItem { text: "Page by page"; onClicked: rail.changeMode(false) }
    }
    ContextMenu {
        id: zoomMenu
        MenuItem { text: "Zoom in"; onClicked: rail.zoomAction("in") }
        MenuItem { text: "Zoom out"; onClicked: rail.zoomAction("out") }
        MenuItem { text: "Reset zoom"; onClicked: rail.zoomAction("reset") }
        MenuItem { text: "Fit to page"; onClicked: rail.zoomAction("page") }
    }
}
