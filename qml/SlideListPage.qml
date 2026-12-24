import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: page
    allowedOrientations: Orientation.All
    property int currentSlide
    property bool pdf: false
    property bool organising: false
    property int draggedPage: -1
    property int dropPage: -1
    property real pointerY: 0
    property real pickupOffset: 0
    property string draggedThumbnail: ""
    readonly property string itemName: pdf ? "Page" : "Slide"
    readonly property real rowHeight: Theme.itemSizeHuge
    property bool submitting: false
    backNavigation: draggedPage < 0 && !submitting
    property string errorText: ""
    readonly property bool canManage: organising && list.count > 0 && !office.busy && !submitting && draggedPage < 0
    signal selected(int slideIndex)
    signal editExisting(int slideIndex)

    function updateDropTarget(y) {
        pointerY = y
        var contentPoint = list.contentY + Math.max(0, Math.min(list.height - 1, y))
        var index = list.indexAt(list.width / 2, contentPoint)
        if (index >= 0)
            dropPage = index
        else if (contentPoint < list.originY + heading.height)
            dropPage = 0
        else if (contentPoint >= list.originY + list.contentHeight - 1)
            dropPage = list.count - 1
    }

    function pageAction(action, index, target) {
        if (!canManage)
            return
        submitting = true
        errorText = ""
        if (pdf)
            office.edit("pdfPageAction", action === "move" ? [action, index, target] : [action, index])
        else
            office.edit("slideAction", [index, "moveSlide", target])
    }

    function finishDrag() {
        var first = draggedPage, last = dropPage
        draggedPage = -1
        dropPage = -1
        if (first >= 0 && last >= 0 && first !== last)
            pageAction("move", first, last)
    }

    function openCurrent() {
        selected(currentSlide)
        pageStack.pop()
    }

    Connections {
        target: office
        onNotice: if (page.submitting && error) page.errorText = message
        onOperationCompleted: if (page.submitting) {
            page.submitting = false
            if (!error) {
                page.currentSlide = office.document.page
                list.positionViewAtIndex(page.currentSlide, ListView.Contain)
            }
        }
    }

    Timer {
        interval: 25
        repeat: true
        running: page.draggedPage >= 0
        onTriggered: {
            var edge = Theme.itemSizeExtraSmall
            var distance = page.pointerY < edge ? page.pointerY - edge
                         : page.pointerY > list.height - edge ? page.pointerY - (list.height - edge) : 0
            if (!distance)
                return
            var maximum = list.originY + Math.max(0, list.contentHeight - list.height)
            list.contentY = Math.max(list.originY, Math.min(maximum, list.contentY + distance / 4))
            page.updateDropTarget(page.pointerY)
        }
    }

    Component {
        id: deletePage
        Dialog {
            property int index
            canAccept: page.canManage && list.count > 1
            DialogHeader { title: "Delete page %1?".arg(index + 1); acceptText: "Delete page" }
            onAccepted: page.pageAction("delete", index)
        }
    }

    SilicaListView {
        id: list
        anchors.fill: parent
        model: office.document.pageCount || 0
        interactive: page.draggedPage < 0
        currentIndex: page.currentSlide
        header: Column {
            id: heading
            width: list.width
            PageHeader { title: page.pdf ? (page.organising ? "Organise pages" : "Page thumbnails") : "Browse slides" }
            Label {
                x: Theme.horizontalPageMargin
                width: parent.width - 2 * x
                height: visible ? implicitHeight + Theme.paddingMedium : 0
                visible: page.organising
                text: page.errorText || (page.pdf ? "Drag a page by its handle to reorder it." : "Drag a slide by its handle to reorder it.")
                wrapMode: Text.WordWrap
                color: page.errorText ? Theme.errorColor : Theme.secondaryColor
            }
        }
        Component.onCompleted: positionViewAtIndex(page.currentSlide, ListView.Contain)
        PullDownMenu {
            visible: page.organising && page.pdf
            MenuItem { text: "Open selected page"; enabled: page.canManage; onClicked: page.openCurrent() }
            MenuItem { text: "Add blank page after selection"; enabled: page.canManage; onClicked: page.pageAction("insert", page.currentSlide) }
            MenuItem { text: "Rotate selected page left"; enabled: page.canManage; onClicked: page.pageAction("left", page.currentSlide) }
            MenuItem { text: "Rotate selected page right"; enabled: page.canManage; onClicked: page.pageAction("right", page.currentSlide) }
            MenuItem {
                text: "Edit existing text"
                enabled: page.canManage
                onClicked: {
                    var index = page.currentSlide
                    pageStack.pop()
                    page.editExisting(index)
                }
            }
            MenuItem {
                text: "Delete selected page"
                enabled: page.canManage && list.count > 1
                onClicked: pageStack.push(deletePage, {index:page.currentSlide})
            }
        }

        delegate: BackgroundItem {
            id: row
            readonly property var thumbnailKey: office.thumbnails[index]
            readonly property bool needsThumbnail: !thumbnailKey && !office.busy
                && y + height >= list.contentY && y <= list.contentY + list.height
            readonly property real shift: {
                if (page.draggedPage < 0 || page.dropPage < 0)
                    return 0
                if (index > page.draggedPage && index <= page.dropPage)
                    return -row.height
                if (index >= page.dropPage && index < page.draggedPage)
                    return row.height
                return 0
            }
            width: list.width
            height: page.rowHeight
            Accessible.name: page.pdf ? "Page %1".arg(index + 1) : "Slide %1".arg(index + 1)
            Accessible.role: Accessible.Button
            onClicked: {
                if (page.organising && page.pdf) {
                    if (page.canManage)
                        page.currentSlide = index
                } else {
                    page.selected(index)
                    pageStack.pop()
                }
            }
            Component.onCompleted: if (needsThumbnail) office.requestThumbnail(index)
            onNeedsThumbnailChanged: if (needsThumbnail) office.requestThumbnail(index)

            Item {
                width: parent.width
                height: parent.height
                y: row.shift
                visible: page.draggedPage !== index
                Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }

                Rectangle {
                    anchors.fill: parent
                    color: Theme.rgba(Theme.highlightBackgroundColor, 0.22)
                    visible: row.down || index === page.currentSlide
                }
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
                    source: row.thumbnailKey ? "image://officefish/" + row.thumbnailKey : ""
                }
                Label {
                    anchors.left: thumbnail.right
                    anchors.leftMargin: Theme.paddingMedium
                    anchors.verticalCenter: parent.verticalCenter
                    text: "%1 %2".arg(page.itemName).arg(index + 1)
                        + (!page.pdf && ((office.document.slides || [])[index] || {}).hidden ? " · Hidden" : "")
                }
                Item {
                    objectName: "pageDragHandle" + index
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.itemSizeSmall
                    height: Theme.itemSizeSmall
                    visible: page.organising
                    Accessible.name: "Reorder %1 %2".arg(page.itemName.toLowerCase()).arg(index + 1)
                    Column {
                        anchors.centerIn: parent
                        spacing: Theme.paddingSmall / 2
                        Repeater {
                            model: 3
                            Rectangle { width: Theme.paddingLarge; height: 2; color: Theme.secondaryColor }
                        }
                    }
                }
            }
        }
        VerticalScrollDecorator {}
    }

    // Keep the touch grab while autoscroll unloads the original row.
    MouseArea {
        anchors.top: list.top
        anchors.bottom: list.bottom
        anchors.right: list.right
        width: Theme.itemSizeSmall
        enabled: page.canManage || page.draggedPage >= 0
        preventStealing: true
        onPressed: {
            var y = list.contentY + mouse.y
            var index = list.indexAt(list.width / 2, y)
            var row = list.itemAt(list.width / 2, y)
            if (index < 0 || !row || Math.abs(y - row.y - row.height / 2) > Theme.itemSizeSmall / 2) {
                mouse.accepted = false
                return
            }
            page.pickupOffset = y - row.y
            page.draggedThumbnail = office.thumbnails[index] || ""
            page.draggedPage = index
            page.dropPage = index
            page.pointerY = mouse.y
        }
        onPositionChanged: if (pressed) page.updateDropTarget(mouse.y)
        onReleased: {
            page.updateDropTarget(mouse.y)
            page.finishDrag()
        }
        onCanceled: {
            page.draggedPage = -1
            page.dropPage = -1
        }
    }

    // The lifted thumbnail follows the finger while rows move into the gap.
    Item {
        anchors.fill: list
        clip: true
        visible: page.draggedPage >= 0
        Rectangle {
            width: parent.width - 2 * Theme.paddingMedium
            height: page.rowHeight - Theme.paddingSmall
            x: Theme.paddingMedium
            y: Math.max(0, Math.min(parent.height - height, page.pointerY - page.pickupOffset))
            radius: Theme.paddingSmall
            color: Qt.tint(Theme.highlightBackgroundColor, Theme.rgba(Theme.primaryColor, 0.12))
            border.color: Theme.highlightColor
            border.width: 2
            Image {
                id: lifted
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * 0.39
                height: parent.height - 2 * Theme.paddingSmall
                fillMode: Image.PreserveAspectFit
                cache: false
                source: visible && page.draggedThumbnail ? "image://officefish/" + page.draggedThumbnail : ""
            }
            Label {
                anchors.left: lifted.right
                anchors.leftMargin: Theme.paddingMedium
                anchors.verticalCenter: parent.verticalCenter
                text: "%1 %2".arg(page.itemName).arg(page.draggedPage + 1)
            }
        }
    }
}
