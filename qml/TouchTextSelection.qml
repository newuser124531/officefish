import QtQuick 2.6

Item {
    id: selection
    property Flickable viewport
    property Item textItem
    property bool editable
    property bool singleLine: false
    property bool allowBackSwipe: false
    property bool dragging: false
    property int fixedPosition: -1
    property int initialStart: -1
    property int initialEnd: -1
    property point pointer: Qt.point(0, 0)
    property bool moving: false
    readonly property bool hasRange: textItem && textItem.selectionStart !== textItem.selectionEnd
    signal backRequested()
    clip: !singleLine

    function positionAt(x, y) {
        var point = textItem.mapFromItem(selection, x, y)
        var px = Math.max(0, Math.min(textItem.width, point.x))
        return singleLine ? textItem.positionAt(px) : textItem.positionAt(px,
                            Math.max(0, Math.min(textItem.height, point.y)))
    }

    function pointFor(position, offsetX, offsetY, textHeight, fontSize) {
        var box = textItem.positionToRectangle(Math.max(0, Math.min(textItem.length, position)))
        return textItem.mapToItem(selection, box.x, box.y + box.height / 2)
    }

    function moveTo(x, y) {
        pointer = Qt.point(x, y)
        moving = true
        var position = positionAt(x, y)
        if (fixedPosition >= 0)
            textItem.select(fixedPosition, position)
        else if (position < initialStart)
            textItem.select(initialEnd, position)
        else if (position > initialEnd)
            textItem.select(initialStart, position)
        else
            textItem.select(initialStart, initialEnd)
    }

    function stop() {
        dragging = false
        moving = false
        fixedPosition = -1
    }

    function selectWord(x, y) {
        if (editable)
            Qt.inputMethod.commit()
        if (viewport)
            viewport.cancelFlick()
        if (singleLine && editable)
            textItem.forceActiveFocus()
        textItem.cursorPosition = positionAt(x, y)
        textItem.selectWord()
        initialStart = textItem.selectionStart
        initialEnd = textItem.selectionEnd
        fixedPosition = -1
        dragging = true
    }

    onVisibleChanged: if (!visible) stop()

    SelectionGesture {
        parent: selection.viewport ? selection.viewport.contentItem : selection
        coordinates: selection
        visible: selection.visible
        enabled: visible
        width: selection.viewport ? selection.viewport.contentWidth : selection.width
        height: selection.viewport ? selection.viewport.contentHeight : selection.height
        allowBackSwipe: selection.allowBackSwipe

        onTappedAt: {
            if (selection.editable)
                Qt.inputMethod.commit()
            selection.textItem.deselect()
            selection.textItem.cursorPosition = selection.positionAt(viewportX, viewportY)
            if (selection.editable) {
                selection.textItem.forceActiveFocus()
                Qt.inputMethod.show()
            }
        }
        onDoubleTappedAt: {
            selection.selectWord(viewportX, viewportY)
            selection.stop()
        }
        onHeldAt: selection.selectWord(viewportX, viewportY)
        onExtendedTo: selection.moveTo(viewportX, viewportY)
        onFinished: selection.stop()
        onBackRequested: selection.backRequested()
    }

    Repeater {
        model: 2
        delegate: SelectionHandle {
            objectName: index === 0 ? "textSelectionStart" : "textSelectionEnd"
            coordinates: selection
            leading: index === 0
            property int position: leading ? selection.textItem.selectionStart : selection.textItem.selectionEnd
            tip: pressed && selection.moving ? selection.pointer
                 : selection.pointFor(position, selection.viewport ? selection.viewport.contentX : 0,
                                      selection.viewport ? selection.viewport.contentY : 0,
                                      selection.textItem.contentHeight, selection.textItem.font.pixelSize)
            visible: pressed || (selection.hasRange && tip.y >= 0 && tip.y <= selection.height)
            onGrabbed: {
                if (selection.viewport)
                    selection.viewport.cancelFlick()
                selection.fixedPosition = leading ? selection.textItem.selectionEnd : selection.textItem.selectionStart
                selection.dragging = true
            }
            onMoved: selection.moveTo(viewportX, viewportY)
            onFinished: selection.stop()
        }
    }

    SelectionScroll {
        viewport: selection.viewport
        pointer: selection.pointer
        tracking: selection.dragging && selection.moving
        onScrolled: selection.moveTo(selection.pointer.x, selection.pointer.y)
    }
}
