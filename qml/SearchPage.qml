import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: searchPage
    allowedOrientations: Orientation.All
    property bool matchCase: false
    property bool whole: false
    property bool replaceAllowed: true
    property var showMatch
    property int startPage: 0
    readonly property bool pdf: office.document.kind === "pdf"
    readonly property var result: office.document.search || ({})
    readonly property bool ready: query.text.trim().length > 0 && !office.busy

    function search(forward) {
        Qt.inputMethod.hide()
        if (pdf)
            office.edit("pdfFind", [startPage, query.text, matchCase, whole, forward])
        else
            office.edit("find", [query.text, matchCase, whole, forward])
    }

    function replace(all) {
        if (!replaceAllowed)
            return
        Qt.inputMethod.hide()
        office.edit("replace", [query.text, replacement.text, matchCase, whole, all])
    }

    SilicaFlickable {
        anchors.fill: parent
        contentHeight: contents.height + Theme.paddingLarge
        Column {
            id: contents
            width: parent.width
            spacing: Theme.paddingSmall
            PageHeader { title: searchPage.replaceAllowed ? "Find and replace" : "Find text" }
            TextField {
                id: query
                width: parent.width
                label: "Find"
                placeholderText: "Search text"
                softwareInputPanelEnabled: true
                EnterKey.enabled: searchPage.ready
                EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                EnterKey.onClicked: searchPage.search(true)
            }
            TextField {
                id: replacement
                width: parent.width
                visible: searchPage.replaceAllowed
                label: "Replace with"
                placeholderText: label
                softwareInputPanelEnabled: true
            }
            ToolRow {
                title: "Match case"
                selected: searchPage.matchCase
                detail: selected ? "On" : "Off"
                onClicked: searchPage.matchCase = !selected
            }
            ToolRow {
                title: office.document.kind === "sheet" ? "Match entire cell" : "Whole words"
                selected: searchPage.whole
                detail: selected ? "On" : "Off"
                onClicked: searchPage.whole = !selected
            }
            ToolRow { title: "Find next"; enabled: searchPage.ready; onClicked: searchPage.search(true) }
            ToolRow { title: "Find previous"; enabled: searchPage.ready; onClicked: searchPage.search(false) }
            ToolRow {
                title: "Show match in document"
                visible: !!searchPage.showMatch
                enabled: !office.busy && searchPage.result.count > 0
                onClicked: {
                    var show = searchPage.showMatch
                    var index = office.document.page
                    pageStack.pop()
                    show(index)
                }
            }
            ToolRow { title: "Replace"; visible: searchPage.replaceAllowed; enabled: searchPage.ready; onClicked: searchPage.replace(false) }
            ToolRow { title: "Replace all"; visible: searchPage.replaceAllowed; enabled: searchPage.ready; onClicked: searchPage.replace(true) }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                wrapMode: Text.WordWrap
                text: searchPage.result.replaced >= 0 ? searchPage.result.replaced + " replaced"
                      : searchPage.result.count === undefined ? ""
                      : searchPage.result.count === 0 ? "No matches"
                      : searchPage.result.count + (searchPage.result.count === 1 ? " match" : " matches")
                        + (office.document.kind === "sheet" ? " · " + office.document.cellAddress : "")
            }
        }
        VerticalScrollDecorator {}
    }
}
