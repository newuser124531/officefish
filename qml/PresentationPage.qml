import QtQuick 2.6
import Sailfish.Silica 1.0

Page {
    id: presenter
    allowedOrientations: Orientation.All
    navigationStyle: PageNavigation.Vertical
    property var slides: []
    property int position: 0
    readonly property int slideIndex: position >= 0 && position < slides.length ? slides[position] : -1
    readonly property var pageSize: (office.document.pageSizes || [])[slideIndex]
    readonly property var slide: (office.document.slides || [])[slideIndex] || ({})
    readonly property string tileKey: "presentation-" + slideIndex
    readonly property var tile: office.tiles[tileKey] || ({})
    property bool showControls: true
    property bool showNotes: false
    property bool frameDelayed: false
    readonly property real topInset: !isLandscape && Screen.hasCutouts ? Screen.topCutout.height : 0
    property double startedAt: Date.now()
    property int elapsed: 0
    readonly property var transition: slide.transition || ({})
    readonly property var nextTile: office.thumbnails[slides[position + 1]] || ""
    property var previousFrame: null
    property int renderedSlide: -1
    property real progress: 1
    readonly property string frame: tile.id || ""
    readonly property bool swipeAdvance: transition.onClick !== false
    readonly property bool horizontalTransition: transition.option !== 3 && transition.option !== 5
    readonly property real side: transition.option === 4 || transition.option === 5 ? 1 : -1

    function move(position) {
        if (!slides.length)
            return
        var target = Math.min(slides.length - 1, Math.max(0, position))
        if (target === presenter.position)
            return
        animation.stop()
        previousFrame = tile.id && target > presenter.position ? {
            id:tile.id, page:slideIndex, key:tileKey, size:tile.size, area:tile.area
        } : null
        progress = previousFrame ? 0 : 1
        presenter.position = target
    }

    function requestNextPreview() {
        if (position + 1 < slides.length)
            office.requestThumbnail(slides[position + 1])
    }

    onFrameChanged: {
        if (!frame || renderedSlide === slideIndex)
            return
        renderedSlide = slideIndex
        if (previousFrame && transition.type >= 1 && transition.type <= 3 && transition.duration > 0) {
            animation.duration = Math.min(transition.duration, 10000)
            animation.restart()
        } else {
            progress = 1
            previousFrame = null
        }
    }

    NumberAnimation {
        id: animation
        target: presenter
        property: "progress"
        from: 0
        to: 1
        onStopped: if (presenter.progress >= 1) presenter.previousFrame = null
    }

    Timer {
        interval: Math.max(250, Math.min(3600000, presenter.transition.afterDuration || 0))
        running: presenter.status === PageStatus.Active && Qt.application.active && presenter.transition.after
            && presenter.renderedSlide === presenter.slideIndex && !animation.running
            && presenter.position + 1 < presenter.slides.length
        onTriggered: presenter.move(presenter.position + 1)
    }

    function requestFrame() {
        if (presenter.status !== PageStatus.Active || !pageSize || pageSize.width <= 0 || pageSize.height <= 0
                || screen.width < 1 || screen.height < 1)
            return
        var scale = Math.min(Math.min(2048, screen.width) / pageSize.width,
                             Math.min(2048, screen.height) / pageSize.height)
        var width = Math.max(1, Math.floor(pageSize.width * scale))
        var height = Math.max(1, Math.floor(pageSize.height * scale))
        frameDelayed = false
        renderWait.restart()
        var tiles = [{page:slideIndex, key:tileKey, size:Qt.size(width, height), area:Qt.rect(0, 0, width, height)}]
        if (previousFrame)
            tiles.push(previousFrame)
        office.requestTiles(tiles)
        requestNextPreview()
    }

    function elapsedLabel() {
        var seconds = elapsed % 60
        return Math.floor(elapsed / 60) + ":" + (seconds < 10 ? "0" : "") + seconds
    }

    onSlideIndexChanged: draw.restart()
    onPageSizeChanged: draw.restart()
    onStatusChanged: if (status === PageStatus.Active) {
        presenter.forceActiveFocus()
        draw.restart()
    }
    Timer { id: draw; interval: 20; onTriggered: presenter.requestFrame() }
    Timer {
        id: renderWait
        interval: 5000
        onTriggered: presenter.frameDelayed = !presenter.tile.id
    }
    Connections { target: office; onRevisionChanged: draw.restart() }
    Timer {
        interval: 1000
        repeat: true
        running: presenter.status === PageStatus.Active && Qt.application.active
        onTriggered: presenter.elapsed = Math.max(0, Math.floor((Date.now() - presenter.startedAt) / 1000))
    }

    Keys.onPressed: {
        switch (event.key) {
        case Qt.Key_Left: case Qt.Key_PageUp: presenter.move(presenter.position - 1); break
        case Qt.Key_Right: case Qt.Key_PageDown: case Qt.Key_Space: presenter.move(presenter.position + 1); break
        case Qt.Key_Home: presenter.move(0); break
        case Qt.Key_End: presenter.move(presenter.slides.length - 1); break
        case Qt.Key_Escape: pageStack.pop(); break
        default: return
        }
        event.accepted = true
    }

    Rectangle { anchors.fill: parent; color: "black" }

    Item {
        id: screen
        anchors.top: parent.top
        anchors.topMargin: presenter.topInset
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: presenter.showNotes ? notes.top : parent.bottom
        onWidthChanged: draw.restart()
        onHeightChanged: draw.restart()
        clip: true
        Image {
            width: parent.width
            height: parent.height
            x: presenter.transition.type === 2 && presenter.horizontalTransition ? -presenter.side * width * presenter.progress : 0
            y: presenter.transition.type === 2 && !presenter.horizontalTransition ? -presenter.side * height * presenter.progress : 0
            fillMode: Image.PreserveAspectFit
            cache: false
            source: presenter.previousFrame ? "image://officefish/" + presenter.previousFrame.id : ""
        }
        Item {
            id: reveal
            readonly property bool wipe: presenter.transition.type === 3 && !!presenter.previousFrame
            x: wipe && presenter.horizontalTransition && presenter.side > 0 ? screen.width - width : 0
            y: wipe && !presenter.horizontalTransition && presenter.side > 0 ? screen.height - height : 0
            width: screen.width * (wipe && presenter.horizontalTransition ? presenter.progress : 1)
            height: screen.height * (wipe && !presenter.horizontalTransition ? presenter.progress : 1)
            clip: wipe
            Image {
                width: screen.width
                height: screen.height
                x: presenter.transition.type === 2 && presenter.horizontalTransition
                    ? presenter.side * width * (1 - presenter.progress) : -reveal.x
                y: presenter.transition.type === 2 && !presenter.horizontalTransition
                    ? presenter.side * height * (1 - presenter.progress) : -reveal.y
                opacity: presenter.transition.type === 1 ? presenter.progress : 1
                fillMode: Image.PreserveAspectFit
                cache: false
                source: presenter.frame ? "image://officefish/" + presenter.frame : ""
            }
        }
        Text {
            anchors.centerIn: parent
            visible: !presenter.tile.id
            color: "white"
            text: presenter.slideIndex < 0 ? "No visible slides"
                  : presenter.frameDelayed ? "Slide took too long. Tap to retry." : "Loading slide…"
            font.pixelSize: Theme.fontSizeSmall
        }
        MouseArea {
            anchors.fill: parent
            property real pressX
            property real pressY
            onPressed: { pressX = mouse.x; pressY = mouse.y }
            onReleased: {
                var distance = mouse.x - pressX
                if (Math.abs(distance) >= Theme.itemSizeSmall && Math.abs(distance) > Math.abs(mouse.y - pressY)) {
                    if (distance > 0 || presenter.swipeAdvance)
                        presenter.move(presenter.position + (distance < 0 ? 1 : -1))
                }
                else if (Math.abs(distance) < Theme.paddingLarge && Math.abs(mouse.y - pressY) < Theme.paddingLarge) {
                    if (presenter.frameDelayed && !presenter.tile.id)
                        draw.restart()
                    else
                        presenter.showControls = !presenter.showControls
                }
            }
        }
    }

    Flickable {
        id: notes
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: controls.visible ? controls.top : parent.bottom
        height: presenter.showNotes ? Math.min(parent.height * 0.32, note.height + 2 * Theme.paddingMedium) : 0
        visible: presenter.showNotes
        clip: true
        contentWidth: width
        contentHeight: note.height + 2 * Theme.paddingMedium
        onVisibleChanged: contentY = 0
        Text {
            id: note
            x: Theme.horizontalPageMargin
            y: Theme.paddingMedium
            width: notes.width - 2 * x - (nextPreview.visible ? nextPreview.width + Theme.paddingMedium : 0)
            wrapMode: Text.Wrap
            textFormat: Text.PlainText
            color: "white"
            font.pixelSize: Theme.fontSizeSmall
            text: presenter.slide.notes || "No speaker notes"
            onTextChanged: notes.contentY = 0
        }
        Image {
            id: nextPreview
            anchors.right: parent.right
            anchors.rightMargin: Theme.horizontalPageMargin
            anchors.top: parent.top
            width: notes.width * 0.30
            height: notes.height
            source: presenter.nextTile ? "image://officefish/" + presenter.nextTile : ""
            visible: !!presenter.nextTile
            fillMode: Image.PreserveAspectFit
            cache: false
            Accessible.name: "Next slide preview"
        }
        VerticalScrollDecorator {}
    }

    Rectangle {
        id: controls
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: bar.height + 2 * Theme.paddingSmall
        visible: presenter.showControls
        color: "black"
        Column {
            id: bar
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            Text {
                anchors.horizontalCenter: parent.horizontalCenter
                color: "white"
                font.pixelSize: Theme.fontSizeExtraSmall
                text: presenter.slideIndex < 0 ? "" :
                      "Slide %1 of %2 · %3".arg(presenter.slideIndex + 1).arg(office.document.pageCount).arg(presenter.elapsedLabel())
            }
            Row {
                width: parent.width
                height: Theme.itemSizeSmall
                CompactButton {
                    width: parent.width / 4
                    height: parent.height
                    text: "Exit"
                    labelColour: "white"
                    onClicked: pageStack.pop()
                }
                CompactButton {
                    width: parent.width / 4
                    height: parent.height
                    text: "‹"
                    labelColour: "white"
                    Accessible.name: "Previous slide"
                    enabled: presenter.position > 0
                    onClicked: presenter.move(presenter.position - 1)
                }
                CompactButton {
                    width: parent.width / 4
                    height: parent.height
                    text: "›"
                    labelColour: "white"
                    Accessible.name: "Next slide"
                    enabled: presenter.position + 1 < presenter.slides.length
                    onClicked: presenter.move(presenter.position + 1)
                }
                CompactButton {
                    width: parent.width / 4
                    height: parent.height
                    text: "Notes"
                    labelColour: "white"
                    primary: presenter.showNotes
                    enabled: presenter.slideIndex >= 0
                    onClicked: presenter.showNotes = !presenter.showNotes
                }
            }
        }
    }
}
