import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: picker
    allowedOrientations: Orientation.All
    property string title
    property string currentValue
    property string resetText
    property var choose
    property var themeColours: []
    property bool linkTheme: false
    readonly property var palette: [
        ["Black", "000000"], ["White", "FFFFFF"], ["Slate", "475569"], ["Grey", "9CA3AF"],
        ["Red", "C62828"], ["Orange", "EF6C00"], ["Yellow", "FDD835"], ["Green", "287C53"],
        ["Cyan", "00838F"], ["Blue", "285ABD"], ["Violet", "743DA6"], ["Magenta", "AC2868"],
        ["Rose", "FFD4DC"], ["Peach", "FFE2BD"], ["Lemon", "FFF4AF"], ["Mint", "C7EADB"],
        ["Ice", "C9E9F2"], ["Sky", "D6E6FF"], ["Lilac", "E8D9FB"], ["Sand", "E8DFD5"]
    ]
    readonly property string customColour: hex.text.trim().replace(/^#/, "").toUpperCase()
    readonly property bool validColour: /^[0-9A-F]{6}$/.test(customColour)

    function selectColour(value) {
        Qt.inputMethod.hide()
        pageStack.pop()
        choose(value)
    }

    SilicaFlickable {
        id: viewport
        anchors.fill: parent
        contentHeight: contents.height + Theme.paddingLarge
        Column {
            id: contents
            width: viewport.width
            spacing: Theme.paddingSmall
            PageHeader { title: picker.title }
            ToolRow {
                title: picker.resetText
                selected: !picker.currentValue
                onClicked: picker.selectColour("")
            }
            SectionTitle { text: "Document theme"; visible: picker.themeColours.length > 0 }
            Grid {
                id: themeGrid
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                columns: Math.max(4, Math.floor(width / Theme.itemSizeSmall))
                spacing: Theme.paddingSmall
                visible: picker.themeColours.length > 0
                Repeater {
                    model: picker.themeColours
                    delegate: BackgroundItem {
                        width: (themeGrid.width - (themeGrid.columns - 1) * themeGrid.spacing) / themeGrid.columns
                        height: Math.max(width, Theme.itemSizeExtraSmall)
                        Accessible.name: "Theme colour #%1".arg(modelData)
                        Accessible.role: Accessible.Button
                        onClicked: picker.selectColour(picker.linkTheme ? "theme:" + index : modelData)
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Theme.paddingSmall / 2
                            radius: 2
                            color: "#" + modelData
                            border.color: Theme.secondaryColor
                        }
                    }
                }
            }
            SectionTitle { text: "Colours"; visible: picker.themeColours.length > 0 }
            Grid {
                id: grid
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                columns: Math.max(4, Math.floor(width / Theme.itemSizeSmall))
                spacing: Theme.paddingSmall
                Repeater {
                    model: picker.palette
                    delegate: BackgroundItem {
                        width: (grid.width - (grid.columns - 1) * grid.spacing) / grid.columns
                        height: Math.max(width, Theme.itemSizeExtraSmall)
                        Accessible.name: modelData[0]
                        Accessible.role: Accessible.Button
                        onClicked: picker.selectColour(modelData[1])
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: Theme.paddingSmall / 2
                            radius: Theme.paddingSmall / 2
                            color: "#" + modelData[1]
                            border.color: Theme.primaryColor
                            border.width: picker.currentValue === modelData[1] ? 3 : 1
                        }
                    }
                }
            }
            TextField {
                id: hex
                width: parent.width
                label: "Custom colour (hex)"
                placeholderText: "#287C53"
                text: picker.currentValue ? "#" + picker.currentValue : ""
                softwareInputPanelEnabled: true
                inputMethodHints: Qt.ImhNoPredictiveText
                EnterKey.enabled: picker.validColour
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: picker.selectColour(picker.customColour)
            }
            CompactButton {
                x: Theme.horizontalPageMargin
                text: "Use custom colour"
                enabled: picker.validColour
                primary: true
                onClicked: picker.selectColour(picker.customColour)
            }
        }
        VerticalScrollDecorator {}
    }
}
