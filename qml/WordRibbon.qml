import QtQuick 2.6
import Sailfish.Silica 1.0

Item {
    id: ribbon
    property string currentTab: "Home"
    property string contextTab: ""
    property Component tools
    property Component home
    signal dismissed()
    readonly property var tabs: (contextTab ? [contextTab] : []).concat(
        ["Home", "Insert", "Layout", "References", "View", "Review"])

    onContextTabChanged: {
        if (contextTab)
            selectTab(contextTab)
        else if (tabs.indexOf(currentTab) < 0)
            selectTab("Home")
    }

    function selectTab(tab) {
        currentTab = tab
        if (!tabList)
            return
        tabList.currentIndex = tabs.indexOf(tab)
        if (tabList.currentIndex >= 0)
            tabList.positionViewAtIndex(tabList.currentIndex, ListView.Contain)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.highlightBackgroundColor, 0.12)
    }

    Item {
        id: header
        width: parent.width
        height: Theme.itemSizeExtraSmall
        SilicaListView {
            id: tabList
            anchors.left: parent.left
            anchors.right: closeButton.left
            height: parent.height
            orientation: ListView.Horizontal
            clip: true
            model: ribbon.tabs
            spacing: Theme.paddingSmall
            delegate: CompactButton {
                text: modelData
                height: tabList.height
                primary: ribbon.currentTab === modelData
                onClicked: ribbon.selectTab(modelData)
            }
        }
        IconButton {
            id: closeButton
            anchors.right: parent.right
            height: parent.height
            width: height
            icon.source: "image://theme/icon-m-close"
            Accessible.name: "Close ribbon"
            onClicked: ribbon.dismissed()
        }
    }

    Loader {
        anchors.top: header.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        sourceComponent: ribbon.currentTab === "Home" ? ribbon.home : ribbon.tools
    }
}
