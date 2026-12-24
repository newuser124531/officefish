import QtQuick 2.6
import Sailfish.Silica 1.0

PinchArea {
    id: canvas
    objectName: "documentCanvas"
    property var document: ({})
    property bool current
    property bool presenting: false
    property bool sheet
    property bool editing
    property bool slide
    property bool formulaSelecting
    property var formulaStart: null
    property var formulaEnd: null
    readonly property bool canSwipeSlides: slide && !editing && !continuous && viewArea.contentWidth <= viewArea.width + 2
    property bool canPoint
    property bool canSelect
    property bool allowBackSwipe
    property bool continuous: true
    readonly property real rulerWidth: sheet ? Math.round(Theme.itemSizeExtraSmall * 0.62) : 0
    readonly property real rulerHeight: sheet ? Math.round(Theme.itemSizeExtraSmall * 0.45) : 0
    readonly property real railWidth: sheet ? 0 : Math.round(Theme.itemSizeExtraSmall * 0.62)
    property int requestedPage: -1
    property bool positioning: false
    property int pagedIndex: 0
    property real zoom: 1
    property real pinchStartZoom: 1
    readonly property real gap: sheet ? 0 : 2 * Theme.paddingSmall
    readonly property int sectionCount: Math.max(1, Math.ceil(viewArea.contentHeight / Math.max(1, viewArea.height)))
    readonly property int sectionIndex: viewArea.height <= 0 || sectionCount === 1 ? 0
        : viewArea.contentY >= viewArea.contentHeight - viewArea.height - 1 ? sectionCount - 1
        : Math.floor((viewArea.contentY + 1) / viewArea.height)
    property var sizes: []
    readonly property real verticalOffset: viewArea.contentY
    readonly property var layout: pageLayout(sizes, viewArea.width, zoom, continuous, pagedIndex)
    readonly property int displayedPage: requestedPage >= 0 && continuous && !sheet ? requestedPage : layout.pages.length ? layout.pages[pageAt(viewArea.contentY + Math.min(gap + 2, viewArea.height / 2))].index : 0
    readonly property real frozenWidth: paneExtent(document.columnEdges, document.frozenColumn, viewArea.width)
    readonly property real frozenHeight: paneExtent(document.rowEdges, document.frozenRow, viewArea.height)
    readonly property var frozenRegions: [
        {key: "frozen-left", x: 0, y: frozenHeight, w: frozenWidth, h: viewArea.height - frozenHeight,
         sourceX: 0, sourceY: viewArea.contentY + frozenHeight},
        {key: "frozen-top", x: frozenWidth, y: 0, w: viewArea.width - frozenWidth, h: frozenHeight,
         sourceX: viewArea.contentX + frozenWidth, sourceY: 0},
        {key: "frozen-corner", x: 0, y: 0, w: frozenWidth, h: frozenHeight,
         sourceX: 0, sourceY: 0}
    ]
    property var visiblePages: []
    property int visibleFirst: -1
    property int visibleLast: -1
    property bool sheetRange: false
    property var pressPoint: null
    property var wordRange: null
    property var dragAnchor: null
    property var pendingRange: null
    property int draggingHandle: -1
    property point selectionPointer: Qt.point(0, 0)
    property bool extending: false
    readonly property var selectionEnds: selectionEndpoints()

    signal tapped(int pageNumber, real xMm, real yMm)
    signal held(int pageNumber, real xMm, real yMm)
    signal doubleTapped(int pageNumber, real xMm, real yMm)
    signal readingDoubleTap(real x, real y)
    signal rangeSelected(var start, var end)
    signal formulaReference(var start, var end)
    signal selectAxis(bool column, int index)
    signal resizeAxis(bool column, int index, real millimetres)
    signal selectSheet()
    signal fillDragged(var end)
    signal slideSwipe(int direction)
    signal readingChanged()
    signal backRequested()

    function paneExtent(edges, index, available) {
        if (!sheet || !layout.pages.length || !edges || !index || index >= edges.length)
            return 0
        return Math.max(0, Math.min(available, edges[index] * layout.pages[0].scale))
    }

    function pointAt(x, y, requirePage) {
        var px = x + (x < frozenWidth ? 0 : viewArea.contentX)
        var py = y + (y < frozenHeight ? 0 : viewArea.contentY)
        var paper = layout.pages[pageAt(py)]
        if (!paper || paper.scale <= 0)
            return null
        var dx = px - paper.x
        var dy = py - paper.y
        if (requirePage && (dx < 0 || dy < 0 || dx >= paper.width || dy >= paper.height))
            return null
        return {page: paper.index, x: Math.max(0, Math.min(paper.width - 0.1, dx)) / paper.scale,
                y: Math.max(0, Math.min(paper.height - 0.1, dy)) / paper.scale}
    }

    function selectionEndpoints() {
        if (sheet) {
            var bounds = document.selectedCell
            if (!sheetRange || !bounds || !bounds.width || !bounds.height)
                return []
            var inset = 0.03
            return [{page: 0, x: bounds.x + inset, y: bounds.y + inset},
                    {page: 0, x: bounds.x + bounds.width - inset, y: bounds.y + bounds.height - inset}]
        }
        var quads = document.selection || []
        if (!quads.length)
            return []
        var first = quads[0]
        var last = quads[quads.length - 1]
        var a = first.points
        var b = last.points
        if (!a || a.length < 8 || !b || b.length < 8)
            return []
        return [{page: first.page, x: (a[0] + a[6]) / 2, y: (a[1] + a[7]) / 2},
                {page: last.page, x: (b[2] + b[4]) / 2, y: (b[3] + b[5]) / 2}]
    }

    function viewportPoint(endpoint) {
        var paper = endpoint && layout.pages[continuous && !sheet ? endpoint.page : 0]
        if (!paper || paper.index !== endpoint.page)
            return Qt.point(-1, -1)
        var x = paper.x + endpoint.x * paper.scale
        var y = paper.y + endpoint.y * paper.scale
        return Qt.point(x - (x < frozenWidth ? 0 : viewArea.contentX),
                        y - (y < frozenHeight ? 0 : viewArea.contentY))
    }

    function overlayPoint(endpoint) {
        var point = viewportPoint(endpoint)
        return point.x === -1 && point.y === -1 ? point : Qt.point(point.x + viewArea.x, point.y + viewArea.y)
    }

    function pointOnOverlayPage(index, x, y) {
        var paper = layout.pages[continuous && !sheet ? index : 0]
        if (!paper || paper.index !== index || paper.scale <= 0)
            return null
        var localX = x - viewArea.x, localY = y - viewArea.y
        var px = localX + (localX < frozenWidth ? 0 : viewArea.contentX) - paper.x
        var py = localY + (localY < frozenHeight ? 0 : viewArea.contentY) - paper.y
        return {page:index, x:Math.max(0, Math.min(paper.width - 0.1, px)) / paper.scale,
                y:Math.max(0, Math.min(paper.height - 0.1, py)) / paper.scale}
    }

    function scrollDrawingDrag(y) {
        var localY = y - viewArea.y
        var edge = Theme.itemSizeExtraSmall
        var distance = localY < edge ? localY - edge
                     : localY > viewArea.height - edge ? localY - (viewArea.height - edge) : 0
        if (distance)
            viewArea.contentY = Math.max(0, Math.min(Math.max(0, viewArea.contentHeight - viewArea.height),
                                               viewArea.contentY + distance / 4))
    }

    function pointFromOverlay(x, y, allowPageMargins) {
        return pointAt(x - viewArea.x, y - viewArea.y, !allowPageMargins)
    }

    function extendSelection(x, y) {
        var end = pointAt(x, y, false)
        if (!end || (!dragAnchor && !pressPoint))
            return
        selectionPointer = Qt.point(x, y)
        extending = true
        var anchor = dragAnchor || pressPoint
        if (!dragAnchor && wordRange && wordRange.length === 2) {
            var earlier = end.page < pressPoint.page || (end.page === pressPoint.page &&
                (end.y < pressPoint.y - 1.5 || (Math.abs(end.y - pressPoint.y) <= 1.5 && end.x < pressPoint.x)))
            anchor = wordRange[earlier ? 1 : 0]
        }
        pendingRange = [anchor, end]
        if (!selectionDelay.running)
            selectionDelay.start()
    }

    function sendSelection() {
        if (pendingRange && canSelect)
            rangeSelected(pendingRange[0], pendingRange[1])
        pendingRange = null
    }

    function finishSelection() {
        selectionDelay.stop()
        sendSelection()
        pressPoint = null
        wordRange = null
        dragAnchor = null
        draggingHandle = -1
        extending = false
    }

    function pageLayout(sizes, width, scale, scrollTogether, index) {
        if (!sizes.length || width <= 2 * gap)
            return {pages: [], width: width, height: 0}
        var first = sheet || scrollTogether ? 0 : Math.max(0, Math.min(index, sizes.length - 1))
        var last = !sheet && scrollTogether ? sizes.length - 1 : first
        var widest = 1
        for (var i = first; i <= last; ++i)
            widest = Math.max(widest, sizes[i].width)
        var pixels = (sheet ? Math.max(4.5, Theme.fontSizeSmall / 5.2) : (width - 2 * gap) / widest) * scale
        var contentWidth = Math.max(width, Math.ceil(widest * pixels) + 2 * gap)
        var y = gap
        var pages = []
        for (var page = first; page <= last; ++page) {
            var w = Math.max(1, Math.round(sizes[page].width * pixels))
            var h = Math.max(1, Math.round(sizes[page].height * pixels))
            pages.push({index: page, x: sheet ? 0 : Math.round((contentWidth - w) / 2),
                           y: y, width: w, height: h, scale: pixels})
            y += h + gap
        }
        return {pages: pages, width: contentWidth, height: y}
    }

    function pageAt(y) {
        var first = 0
        var last = layout.pages.length - 1
        while (first < last) {
            var halfway = Math.floor((first + last) / 2)
            var page = layout.pages[halfway]
            if (page.y + page.height + gap <= y)
                first = halfway + 1
            else
                last = halfway
        }
        return first
    }

    function updateTiles() {
        if (presenting)
            return
        if (!current || !layout.pages.length || viewArea.height <= 0) {
            visiblePages = []
            visibleFirst = -1
            visibleLast = -1
            office.requestTiles([])
            return
        }
        var start = pageAt(viewArea.contentY)
        var end = pageAt(viewArea.contentY + viewArea.height)
        if (visibleFirst !== start || visibleLast !== end || visiblePages[0] !== layout.pages[start]) {
            visibleFirst = start
            visibleLast = end
            visiblePages = layout.pages.slice(start, end + 1)
        }
        var tiles = []
        var padding = Theme.itemSizeSmall
        for (var i = start; i <= end; ++i) {
            var page = layout.pages[i]
            var x = Math.max(0, Math.floor(viewArea.contentX - page.x - padding))
            var y = Math.max(0, Math.floor(viewArea.contentY - page.y - padding))
            tiles.push({page: page.index, size: Qt.size(page.width, page.height),
                           area: Qt.rect(x, y, Math.min(2048, Math.ceil(viewArea.width + 2 * padding)),
                                         Math.min(2048, Math.ceil(viewArea.height + 2 * padding)))})
        }
        if (sheet && layout.pages.length) {
            var grid = layout.pages[0]
            for (var pane = 0; pane < frozenRegions.length; ++pane) {
                var region = frozenRegions[pane]
                if (region.w > 0 && region.h > 0) {
                    var sx = Math.max(0, Math.floor(region.sourceX - padding))
                    var sy = Math.max(0, Math.floor(region.sourceY - padding))
                    tiles.push({page: 0, key: region.key, size: Qt.size(grid.width, grid.height),
                        area: Qt.rect(sx, sy, Math.min(2048, Math.ceil(region.w + 2 * padding)),
                                              Math.min(2048, Math.ceil(region.h + 2 * padding)))})
                }
            }
        }
        office.requestTiles(tiles)
    }

    function schedule() {
        if (!drawDelay.running)
            drawDelay.start()
    }

    function readingPosition() {
        var paper = layout.pages[continuous && !sheet ? displayedPage : 0]
        if (!paper)
            return null
        return {path: document.path, page: displayedPage, continuous: continuous, zoom: zoom,
            x: viewArea.contentX / Math.max(1, viewArea.contentWidth),
            offset: (viewArea.contentY - paper.y) / Math.max(1, paper.height)}
    }

    function restoreReadingPosition(position) {
        viewArea.cancelFlick()
        setZoom(position.zoom || 1, 0, 0)
        var index = position.page === undefined ? pagedIndex : position.page
        var paper = layout.pages[continuous && !sheet ? index : 0]
        if (!paper)
            return
        positioning = true
        viewArea.contentX = Math.max(0, Math.min(viewArea.contentWidth - viewArea.width,
                                                (position.x || 0) * viewArea.contentWidth))
        viewArea.contentY = Math.max(0, Math.min(viewArea.contentHeight - viewArea.height,
                                    paper.y + (position.offset || 0) * paper.height))
        requestedPage = paper.index
        positioning = false
        positionChanged.restart()
        schedule()
    }

    function goToStart() {
        requestedPage = -1
        viewArea.cancelFlick()
        viewArea.contentX = 0
        viewArea.contentY = 0
        schedule()
    }

    function goToPage(index) {
        if (!continuous || sheet || !layout.pages[index]) {
            goToStart()
            return
        }
        viewArea.cancelFlick()
        positioning = true
        viewArea.contentY = Math.max(0, Math.min(layout.pages[index].y, viewArea.contentHeight - viewArea.height))
        requestedPage = index
        positioning = false
        readingChanged()
        positionChanged.restart()
        schedule()
    }

    function goToSection(index) {
        viewArea.cancelFlick()
        viewArea.contentY = Math.max(0, Math.min(viewArea.contentHeight - viewArea.height, index * viewArea.height))
    }

    function goToPoint(index, x, y) {
        var paper = layout.pages[continuous && !sheet ? index : 0]
        if (!paper || paper.index !== index)
            return
        viewArea.cancelFlick()
        positioning = true
        var px = paper.x + x * paper.scale
        var py = paper.y + y * paper.scale
        if (!sheet || px >= frozenWidth)
            viewArea.contentX = Math.max(0, Math.min(viewArea.contentWidth - viewArea.width,
                px - Math.max(frozenWidth, viewArea.width / 2)))
        if (!sheet || py >= frozenHeight)
            viewArea.contentY = Math.max(0, Math.min(viewArea.contentHeight - viewArea.height,
                py - Math.max(frozenHeight, viewArea.height / 4)))
        requestedPage = index
        positioning = false
        positionChanged.restart()
        schedule()
    }

    function revealCell(left, top, right, bottom) {
        var paper = layout.pages[0]
        if (!sheet || !paper)
            return
        var x = paper.x + left * paper.scale, y = paper.y + top * paper.scale
        var endX = paper.x + right * paper.scale, endY = paper.y + bottom * paper.scale
        if ((x >= frozenWidth && x < viewArea.contentX + frozenWidth)
                || (y >= frozenHeight && y < viewArea.contentY + frozenHeight)
                || endX > viewArea.contentX + viewArea.width || endY > viewArea.contentY + viewArea.height)
            goToPoint(0, left, top)
    }

    function caretRect(cursor) {
        if (!cursor || cursor.page === undefined)
            return Qt.rect(0, 0, 1, Theme.fontSizeSmall)
        var page = layout.pages[continuous && !sheet ? cursor.page : 0]
        if (!page || page.index !== cursor.page)
            return Qt.rect(0, 0, 1, Theme.fontSizeSmall)
        return Qt.rect(page.x + cursor.x1 * page.scale - viewArea.contentX,
                       page.y + cursor.y1 * page.scale - viewArea.contentY,
                       2, Math.max(2, Math.abs(cursor.y2 - cursor.y1) * page.scale))
    }

    function revealCaret(cursor) {
        if (!cursor || cursor.page === undefined)
            return
        var r = caretRect(cursor)
        if (r.y < gap || r.y + r.height + gap > viewArea.height)
            viewArea.contentY = Math.max(0, Math.min(viewArea.contentHeight - viewArea.height,
                       viewArea.contentY + r.y - viewArea.height / 3))
    }

    function setZoom(next, centerX, centerY) {
        var bounded = Math.max(0.05, Math.min(4, next))
        if (Math.abs(zoom - bounded) < 0.01)
            return
        var previous = layout.pages[pageAt(viewArea.contentY + centerY)]
        var x = viewArea.contentX + centerX
        var y = viewArea.contentY + centerY
        var ratio = bounded / zoom
        zoom = bounded
        if (previous) {
            var updated = layout.pages[continuous && !sheet ? previous.index : 0]
            if (updated) {
                viewArea.contentX = Math.max(0, Math.min(viewArea.contentWidth - viewArea.width,
                    updated.x + (x - previous.x) * ratio - centerX))
                viewArea.contentY = Math.max(0, Math.min(viewArea.contentHeight - viewArea.height,
                    updated.y + (y - previous.y) * ratio - centerY))
            }
        }
    }

    function zoomBy(factor) { setZoom(zoom * factor, width / 2, height / 2) }
    function resetZoom() { setZoom(1, viewArea.width / 2, viewArea.height / 2) }
    function fitWidth() {
        var page = layout.pages[continuous && !sheet ? displayedPage : 0]
        if (!page)
            return
        setZoom(zoom * (viewArea.width - 2 * gap) / page.width, 0, 0)
        if (!sheet)
            goToPage(page.index)
    }

    function fitPage() {
        var page = layout.pages[continuous && !sheet ? displayedPage : 0]
        if (!page)
            return
        setZoom(zoom * Math.min((viewArea.width - 2 * gap) / page.width,
                               (viewArea.height - 2 * gap) / page.height), viewArea.width / 2, 0)
        if (!sheet)
            goToPage(page.index)
    }

    onDocumentChanged: {
        var next = document.pageSizes || []
        if (sizes.length !== next.length || next.some(function(size, index) {
            return sizes[index].width !== size.width || sizes[index].height !== size.height
        }))
            sizes = next
        if (pressPoint && !wordRange && !extending)
            wordRange = selectionEndpoints()
    }
    onCanSelectChanged: if (!canSelect) finishSelection()
    onCurrentChanged: schedule()
    onPresentingChanged: schedule()
    onLayoutChanged: schedule()
    onPagedIndexChanged: {
        if (!continuous && !sheet)
            goToStart()
        readingChanged()
    }
    onFrozenWidthChanged: schedule()
    onFrozenHeightChanged: schedule()
    onDisplayedPageChanged: positionChanged.restart()
    onZoomChanged: readingChanged()
    onContinuousChanged: readingChanged()
    onPinchStarted: pinchStartZoom = zoom
    onPinchUpdated: setZoom(pinchStartZoom * pinch.scale, pinch.center.x, pinch.center.y)

    Timer { id: positionChanged; interval: 0; onTriggered: canvas.readingChanged() }
    Timer { id: drawDelay; interval: 25; onTriggered: canvas.updateTiles() }
    Timer { id: selectionDelay; interval: 45; onTriggered: canvas.sendSelection() }
    Connections { target: office; onRevisionChanged: canvas.schedule() }

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.primaryColor, 0.08)
    }

    Flickable {
        id: viewArea
        objectName: "documentViewport"
        anchors.fill: parent
        anchors.leftMargin: canvas.rulerWidth
        anchors.topMargin: canvas.rulerHeight
        anchors.rightMargin: canvas.railWidth
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: Math.max(width, canvas.layout.width)
        contentHeight: Math.max(height, canvas.layout.height)
        onContentXChanged: {
            canvas.schedule()
            canvas.readingChanged()
        }
        onContentYChanged: {
            if (!canvas.positioning)
                canvas.requestedPage = -1
            canvas.schedule()
            canvas.readingChanged()
        }
        onWidthChanged: canvas.schedule()
        onHeightChanged: canvas.schedule()
        onMovementEnded: {
            if (canvas.sheet && !canvas.continuous && height > 0)
                canvas.goToSection(Math.max(canvas.sectionIndex, Math.round(contentY / height)))
        }

        Repeater {
            model: canvas.visiblePages
            delegate: Rectangle {
                id: paper
                readonly property var geometry: modelData
                readonly property var tile: office.tiles[geometry.index] || ({})
                x: geometry.x
                y: geometry.y
                width: geometry.width
                height: geometry.height
                color: "white"
                clip: true

                Image {
                    // Keep the previous tile scaled while a tile at the new zoom is rendered.
                    readonly property real scaleX: paper.tile.size ? paper.width / paper.tile.size.width : 1
                    readonly property real scaleY: paper.tile.size ? paper.height / paper.tile.size.height : 1
                    visible: !!paper.tile.id
                    x: paper.tile.area ? paper.tile.area.x * scaleX : 0
                    y: paper.tile.area ? paper.tile.area.y * scaleY : 0
                    width: paper.tile.area ? paper.tile.area.width * scaleX : 0
                    height: paper.tile.area ? paper.tile.area.height * scaleY : 0
                    cache: false
                    source: visible ? "image://officefish/" + paper.tile.id : ""
                }

                Rectangle {
                    readonly property var bounds: canvas.document.selectedCell || ({})
                    visible: canvas.sheet && bounds.width > 0
                    x: (bounds.x || 0) * paper.geometry.scale
                    y: (bounds.y || 0) * paper.geometry.scale
                    width: (bounds.width || 0) * paper.geometry.scale
                    height: (bounds.height || 0) * paper.geometry.scale
                    border.color: "#007d73"
                    border.width: 2
                    color: "transparent"
                }

                Rectangle {
                    readonly property var cursor: canvas.document.cursor || ({})
                    visible: canvas.editing && !canvas.sheet && cursor.page === paper.geometry.index
                    x: (cursor.x1 || 0) * paper.geometry.scale
                    y: (cursor.y1 || 0) * paper.geometry.scale
                    width: 2
                    height: Math.abs((cursor.y2 || 0) - (cursor.y1 || 0)) * paper.geometry.scale
                    color: "#007d73"
                }

                Repeater {
                    model: canvas.sheet ? [] : canvas.document.selection || []
                    delegate: Rectangle {
                        readonly property var points: modelData.points
                        readonly property real boundLeft: Math.min(points[0], points[2], points[4], points[6])
                        readonly property real boundRight: Math.max(points[0], points[2], points[4], points[6])
                        readonly property real boundTop: Math.min(points[1], points[3], points[5], points[7])
                        readonly property real boundBottom: Math.max(points[1], points[3], points[5], points[7])
                        visible: modelData.page === paper.geometry.index
                        x: boundLeft * paper.geometry.scale
                        y: boundTop * paper.geometry.scale
                        width: (boundRight - boundLeft) * paper.geometry.scale
                        height: (boundBottom - boundTop) * paper.geometry.scale
                        color: "#5588bfff"
                    }
                }

            }
        }
        SelectionGesture {
            coordinates: viewArea
            width: viewArea.contentWidth
            height: viewArea.contentHeight
            enabled: canvas.canPoint || canvas.canSelect || canvas.slide
            allowHold: canvas.canSelect || canvas.formulaSelecting
            allowPageSwipe: canvas.canSwipeSlides
            onPageSwiped: canvas.slideSwipe(direction)
            allowBackSwipe: canvas.allowBackSwipe
            onTappedAt: {
                var at = canvas.pointAt(viewportX, viewportY, true)
                canvas.sheetRange = false
                if (at)
                    canvas.tapped(at.page, at.x, at.y)
            }
            onDoubleTappedAt: {
                if (!canvas.editing) {
                    canvas.readingDoubleTap(viewportX, viewportY)
                    return
                }
                var at = canvas.pointAt(viewportX, viewportY, true)
                if (at)
                    canvas.doubleTapped(at.page, at.x, at.y)
            }
            onHeldAt: {
                var at = canvas.pointAt(viewportX, viewportY, true)
                if (!at)
                    return
                viewArea.cancelFlick()
                if (canvas.formulaSelecting) {
                    canvas.formulaStart = at
                    canvas.formulaEnd = at
                    return
                }
                canvas.pressPoint = at
                canvas.wordRange = null
                canvas.sheetRange = canvas.sheet
                canvas.held(at.page, at.x, at.y)
            }
            onExtendedTo: {
                if (canvas.formulaStart) {
                    var point = canvas.pointAt(viewportX, viewportY, true)
                    if (point)
                        canvas.formulaEnd = point
                } else {
                    canvas.extendSelection(viewportX, viewportY)
                }
            }
            onFinished: {
                if (canvas.formulaStart) {
                    canvas.formulaReference(canvas.formulaStart, canvas.formulaEnd)
                    canvas.formulaStart = null
                    canvas.formulaEnd = null
                } else {
                    canvas.finishSelection()
                }
            }
            onBackRequested: canvas.backRequested()
        }
        VerticalScrollDecorator { visible: canvas.sheet }
        HorizontalScrollDecorator {}
    }

    Item {
        anchors.fill: viewArea
        z: 2
        clip: true

        Repeater {
            model: 2
            delegate: SelectionHandle {
                objectName: index === 0 ? "documentSelectionStart" : "documentSelectionEnd"
                coordinates: parent
                leading: index === 0
                tip: canvas.draggingHandle < 0 ? canvas.viewportPoint(canvas.selectionEnds[index])
                    : index === canvas.draggingHandle ? (canvas.extending ? canvas.selectionPointer :
                        canvas.viewportPoint(canvas.selectionEnds[index])) : canvas.viewportPoint(canvas.dragAnchor)
                visible: pressed || (canvas.canSelect && canvas.selectionEnds.length === 2
                        && tip.x >= 0 && tip.x <= viewArea.width && tip.y >= 0 && tip.y <= viewArea.height)
                onGrabbed: {
                    canvas.dragAnchor = canvas.selectionEnds[1 - index]
                    canvas.draggingHandle = index
                    viewArea.cancelFlick()
                }
                onMoved: canvas.extendSelection(viewportX, viewportY)
                onFinished: canvas.finishSelection()
            }
        }
    }

    SelectionScroll {
        viewport: viewArea
        pointer: canvas.selectionPointer
        tracking: canvas.extending
        horizontal: true
        onScrolled: canvas.extendSelection(canvas.selectionPointer.x, canvas.selectionPointer.y)
    }

    MouseArea {
        id: fillGrip
        parent: canvas
        z: 3
        readonly property var bounds: canvas.document.selectedCell || ({})
        readonly property point corner: bounds.width > 0 ? canvas.overlayPoint({
            page:0, x:bounds.x + bounds.width, y:bounds.y + bounds.height
        }) : Qt.point(-1, -1)
        property point pointer: corner
        width: Theme.itemSizeExtraSmall * 0.54
        height: width
        x: corner.x + (canvas.sheetRange ? width * 0.65 : 1) - width / 2
        y: corner.y - height / 2
        visible: pressed || (canvas.sheet && canvas.editing && !canvas.formulaSelecting && !office.busy
                 && corner.x >= viewArea.x && corner.x + width / 2 < viewArea.x + viewArea.width
                 && corner.y >= viewArea.y && corner.y < viewArea.y + viewArea.height)
        preventStealing: true
        Accessible.name: "Drag to fill cells"
        onPressed: { pointer = corner; viewArea.cancelFlick() }
        onPositionChanged: if (pressed) pointer = mapToItem(canvas, mouse.x, mouse.y)
        onReleased: {
            var at = canvas.pointFromOverlay(pointer.x, pointer.y)
            if (at && Math.abs(pointer.x - corner.x) + Math.abs(pointer.y - corner.y) > Theme.paddingSmall)
                canvas.fillDragged(at)
        }
        Rectangle {
            anchors.centerIn: parent
            width: Theme.paddingMedium
            height: width
            radius: 2
            color: "#007d73"
            border.color: "#e5fff7"
        }
    }

    Repeater {
        model: canvas.sheet ? 3 : 0
        delegate: Rectangle {
            readonly property var region: canvas.frozenRegions[index]
            readonly property var tile: office.tiles[region.key] || ({})
            readonly property var bounds: canvas.document.selectedCell || ({})
            readonly property real scale: canvas.layout.pages.length ? canvas.layout.pages[0].scale : 0
            x: viewArea.x + region.x
            y: viewArea.y + region.y
            width: region.w
            height: region.h
            visible: width > 0 && height > 0
            clip: true
            color: "white"

            Image {
                x: tile.area ? tile.area.x - region.sourceX : 0
                y: tile.area ? tile.area.y - region.sourceY : 0
                width: tile.area ? tile.area.width : 0
                height: tile.area ? tile.area.height : 0
                cache: false
                source: tile.id ? "image://officefish/" + tile.id : ""
            }
            Rectangle {
                visible: bounds.width > 0
                x: (bounds.x || 0) * scale - region.sourceX
                y: (bounds.y || 0) * scale - region.sourceY
                width: (bounds.width || 0) * scale
                height: (bounds.height || 0) * scale
                border.width: 2
                border.color: "#007d73"
                color: "transparent"
            }
        }
    }

    GridRuler {
        objectName: "sheetColumns"
        visible: canvas.sheet
        columns: true
        x: viewArea.x + canvas.frozenWidth
        width: viewArea.width - canvas.frozenWidth
        height: canvas.rulerHeight
        scalePerMm: canvas.layout.pages.length ? canvas.layout.pages[0].scale : 0
        edges: canvas.document.columnEdges || []
        offset: viewArea.contentX + canvas.frozenWidth
        selected: canvas.document.column === undefined ? -1 : canvas.document.column
        interactive: canvas.editing && !office.busy && !canvas.formulaSelecting
        onSelectedAxis: canvas.selectAxis(true, index)
        onResizedAxis: canvas.resizeAxis(true, index, millimetres)
    }
    GridRuler {
        visible: canvas.sheet
        y: viewArea.y + canvas.frozenHeight
        width: canvas.rulerWidth
        height: viewArea.height - canvas.frozenHeight
        scalePerMm: canvas.layout.pages.length ? canvas.layout.pages[0].scale : 0
        edges: canvas.document.rowEdges || []
        offset: viewArea.contentY + canvas.frozenHeight
        selected: canvas.document.row === undefined ? -1 : canvas.document.row
        interactive: canvas.editing && !office.busy && !canvas.formulaSelecting
        onSelectedAxis: canvas.selectAxis(false, index)
        onResizedAxis: canvas.resizeAxis(false, index, millimetres)
    }
    GridRuler {
        visible: canvas.sheet && canvas.frozenWidth > 0
        columns: true
        x: viewArea.x
        width: canvas.frozenWidth
        height: canvas.rulerHeight
        scalePerMm: canvas.layout.pages.length ? canvas.layout.pages[0].scale : 0
        edges: canvas.document.columnEdges || []
        selected: canvas.document.column === undefined ? -1 : canvas.document.column
        interactive: canvas.editing && !office.busy && !canvas.formulaSelecting
        onSelectedAxis: canvas.selectAxis(true, index)
        onResizedAxis: canvas.resizeAxis(true, index, millimetres)
    }
    GridRuler {
        visible: canvas.sheet && canvas.frozenHeight > 0
        y: viewArea.y
        width: canvas.rulerWidth
        height: canvas.frozenHeight
        scalePerMm: canvas.layout.pages.length ? canvas.layout.pages[0].scale : 0
        edges: canvas.document.rowEdges || []
        selected: canvas.document.row === undefined ? -1 : canvas.document.row
        interactive: canvas.editing && !office.busy && !canvas.formulaSelecting
        onSelectedAxis: canvas.selectAxis(false, index)
        onResizedAxis: canvas.resizeAxis(false, index, millimetres)
    }
    Rectangle {
        visible: canvas.sheet
        width: canvas.rulerWidth
        height: canvas.rulerHeight
        color: "#dce5df"
        MouseArea {
            anchors.fill: parent
            enabled: canvas.editing && !office.busy && !canvas.formulaSelecting
            Accessible.name: "Select entire sheet"
            onClicked: canvas.selectSheet()
        }
    }
    ScrollHandle {
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        width: canvas.railWidth
        viewport: canvas.sheet ? null : viewArea
    }
}
