import QtQuick 2.6
import Sailfish.Silica 1.0
import OfficeFish 1.0

PinchArea {
    id: view
    property var document: ({})
    readonly property string currentGrammar: document.sourceGrammar || document.formatId || ""
    property bool editing
    property bool formatted
    property bool wrapLines: true
    property bool whitespace: false
    property bool indentGuides: true
    property bool live
    property bool continuous: true
    property bool allowBackSwipe: false
    property real zoom: 1
    property real pinchStartZoom: 1
    property string loadedPath: ""
    property var lineStarts: [0]
    property var lastEmptyMatch: null
    readonly property alias typing: editor.activeFocus
    readonly property alias draft: editor.text
    readonly property bool hasSelection: editor.selectionStart !== editor.selectionEnd
    readonly property bool canPaste: editor.canPaste
    readonly property alias canUndo: editor.canUndo
    readonly property alias canRedo: editor.canRedo
    readonly property int lineCount: lineStarts.length
    readonly property var shownLines: visibleLines(code.contentY, code.height, editor.width, editor.contentHeight,
                                                   editor.font.pixelSize, lineStarts)
    property var matchingBrackets: []
    readonly property bool pending: live && loadedPath === (document.sessionId || document.path)
                                    && editor.text !== (document.sourceText || "")
    readonly property bool dark: Theme.primaryColor.r + Theme.primaryColor.g + Theme.primaryColor.b > 1.5
    readonly property real gutter: Theme.itemSizeExtraSmall * 0.9
    readonly property var viewport: formatted ? preview : code
    readonly property int sectionCount: Math.max(1, Math.ceil(viewport.contentHeight / Math.max(1, viewport.height)))
    readonly property int sectionIndex: sectionAt(viewport.contentY, viewport.contentHeight, viewport.height)
    signal textUpdate(string value)
    signal backRequested()
    signal readingChanged()
    signal searchRequested()
    signal lineRequested()
    signal saveRequested()

    function pauseTyping() {
        Qt.inputMethod.commit()
        editor.focus = false
        Qt.inputMethod.hide()
        flush()
    }

    function resumeTyping() {
        if (editing && !formatted)
            editor.forceActiveFocus()
    }

    function readingPosition() {
        return {kind:"source", path:document.path, cursor:editor.cursorPosition, zoom:zoom, wrap:wrapLines,
            formatted:formatted, continuous:continuous, whitespace:whitespace, indentGuides:indentGuides,
            codeX:code.contentX, codeY:code.contentY, previewY:preview.contentY}
    }

    function restoreReadingPosition(position) {
        adjustZoom(Number(position.zoom) || 1)
        wrapLines = position.wrap !== false
        whitespace = position.whitespace === true
        indentGuides = position.indentGuides !== false
        editor.cursorPosition = Math.max(0, Math.min(editor.length, Number(position.cursor) || 0))
        code.contentX = Math.max(0, Math.min(code.contentWidth - code.width, Number(position.codeX) || 0))
        code.contentY = Math.max(0, Math.min(code.contentHeight - code.height, Number(position.codeY) || 0))
        preview.contentY = Math.max(0, Math.min(preview.contentHeight - preview.height, Number(position.previewY) || 0))
    }

    function sectionAt(y, contentHeight, height) {
        if (height <= 0 || contentHeight <= height)
            return 0
        return y >= contentHeight - height - 1 ? sectionCount - 1
                                             : Math.floor((y + 1) / height)
    }

    function goToSection(index) {
        viewport.cancelFlick()
        viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, index * viewport.height))
    }

    function snapSection() {
        if (!continuous && !editor.activeFocus && viewport.height > 0) {
            var nearest = Math.round(viewport.contentY / viewport.height)
            goToSection(Math.max(nearest, sectionIndex))
        }
    }

    function adjustZoom(value) {
        zoom = Math.max(0.55, Math.min(3, value))
    }

    function rebuildLineStarts() {
        var starts = [0]
        for (var index = editor.text.indexOf("\n"); index >= 0; index = editor.text.indexOf("\n", index + 1))
            starts.push(index + 1)
        lineStarts = starts
    }

    function visibleLines(y, height, width, textHeight, fontSize, starts) {
        var rows = []
        if (!live || formatted || width <= 0 || height <= 0)
            return rows
        var position = editor.positionAt(0, Math.max(0, y - editor.y))
        var first = 0
        var end = starts.length
        while (first + 1 < end) {
            var middle = Math.floor((first + end) / 2)
            if (starts[middle] <= position)
                first = middle
            else
                end = middle
        }
        for (var line = first; line < starts.length; ++line) {
            if (starts[line] > editor.length)
                break
            var rect = editor.positionToRectangle(starts[line])
            var top = rect.y + editor.y - y
            if (top >= height)
                break
            if (top + rect.height > 0)
                rows.push({number: line + 1, start:starts[line], top: top, height: rect.height})
        }
        return rows
    }

    function restyle() {
        syntax.install(editor.textDocument, currentGrammar, dark)
        syntax.showWhitespace(editor.textDocument, whitespace)
    }

    function indentPositions(line) {
        var result = []
        var column = 0
        for (var index = line.start; index < Math.min(editor.length, line.start + 256); ++index) {
            var character = editor.text.charAt(index)
            if (character === " ")
                column += 1
            else if (character === "\t")
                column += 4 - (column % 4)
            else
                break
            if (column % 4 === 0)
                result.push(editor.positionToRectangle(index + 1).x)
        }
        return result
    }

    function syncDocument() {
        var path = live ? document.sessionId || document.path || "" : ""
        if (path === loadedPath)
            return
        lintDelay.stop()
        syntax.clearPreview()
        loadedPath = path
        editor.text = path ? document.sourceText || "" : ""
        editor.cursorPosition = 0
        code.contentY = 0
        preview.contentY = 0
        rebuildLineStarts()
        if (path)
            restyle()
    }

    function flush() {
        lintDelay.stop()
        if (pending)
            textUpdate(editor.text)
    }

    function formatJson() {
        var formattedText = office.formattedJson(editor.text)
        if (formattedText !== editor.text) {
            var caret = editor.cursorPosition
            editor.remove(0, editor.length)
            editor.insert(0, formattedText)
            editor.cursorPosition = Math.min(caret, editor.length)
            flush()
        }
    }

    function findText(query, forward, matchCase, whole, regex) {
        var offset = forward ? editor.selectionEnd : editor.selectionStart
        if (regex && lastEmptyMatch && lastEmptyMatch.offset === offset && editor.selectionStart === editor.selectionEnd
                && lastEmptyMatch.query === query && lastEmptyMatch.matchCase === matchCase && lastEmptyMatch.whole === whole)
            offset += forward ? 1 : -1
        var match = syntax.find(editor.text, query, offset, forward, matchCase, whole, regex)
        if (match.start < 0)
            return match.error || "No matching text"
        lastEmptyMatch = match.start === match.end
            ? {offset:match.start, query:query, matchCase:matchCase, whole:whole} : null
        editor.select(match.start, match.end)
        code.contentY = Math.max(0, Math.min(code.contentHeight - code.height,
            editor.positionToRectangle(match.start).y - Theme.paddingMedium))
        return ""
    }

    function previewReplacement(query, value, matchCase, whole, regex) {
        return syntax.preview(editor.textDocument, editor.text, query, value, matchCase, whole, regex)
    }

    function clearReplacementPreview() { syntax.clearPreview() }

    function replaceText(query, value, all, matchCase, whole, regex) {
        if (!editing)
            return ({})
        var result = all ? syntax.applyPreview(editor.textDocument)
            : syntax.replace(editor.textDocument, editor.text, query, value,
                             editor.selectionStart, editor.selectionEnd, matchCase, whole, regex)
        if (result.count > 0) {
            flush()
            if (!all)
                findText(query, true, matchCase, whole, regex)
        }
        return result
    }

    function clipboardAction(action) {
        if (!editing)
            return
        if (action === "copy")
            editor.copy()
        else if (action === "cut")
            editor.cut()
        else if (action === "paste")
            editor.paste()
        else if (hasSelection)
            editor.remove(editor.selectionStart, editor.selectionEnd)
        if (action !== "copy")
            flush()
    }

    function undoText() { if (editing) { editor.undo(); flush() } }
    function redoText() { if (editing) { editor.redo(); flush() } }

    function goToLine(line) {
        rebuildLineStarts()
        if (line > 0 && line <= lineStarts.length) {
            editor.cursorPosition = lineStarts[line - 1]
            code.contentY = Math.max(0, Math.min(code.contentHeight - code.height,
                editor.positionToRectangle(editor.cursorPosition).y - Theme.paddingMedium))
        }
    }

    onCurrentGrammarChanged: if (live) restyle()
    onDocumentChanged: syncDocument()
    onLiveChanged: syncDocument()
    onDarkChanged: if (live) restyle()
    onFormattedChanged: {
        editor.deselect()
        rendered.deselect()
        readingChanged()
    }
    onZoomChanged: readingChanged()
    onWrapLinesChanged: { whitespaceUpdate.restart(); readingChanged() }
    onWhitespaceChanged: { whitespaceUpdate.restart(); readingChanged() }
    onIndentGuidesChanged: readingChanged()
    Component.onCompleted: syncDocument()
    onPinchStarted: pinchStartZoom = zoom
    onPinchUpdated: adjustZoom(pinchStartZoom * pinch.scale)

    SourceStyler { id: syntax }
    Timer { id: lintDelay; interval: 380; onTriggered: view.flush() }
    Timer { id: lineDelay; interval: 70; onTriggered: view.rebuildLineStarts() }
    Timer { id: whitespaceUpdate; interval: 0; onTriggered: syntax.showWhitespace(editor.textDocument, view.whitespace) }
    Timer {
        id: bracketDelay
        interval: 45
        onTriggered: view.matchingBrackets = syntax.brackets(editor.text, editor.cursorPosition, view.currentGrammar)
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.rgba(Theme.primaryColor, view.dark ? 0.06 : 0.035)
    }

    Flickable {
        id: code
        objectName: "sourceCodeViewport"
        anchors.fill: parent
        visible: !view.formatted
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: view.wrapLines ? width : Math.max(width, editor.x + editor.contentWidth + Theme.paddingSmall)
        contentHeight: Math.max(height, editor.contentHeight + 2 * Theme.paddingSmall)
        flickableDirection: view.wrapLines ? Flickable.VerticalFlick : Flickable.AutoFlickDirection
        onMovementEnded: view.snapSection()
        onContentXChanged: view.readingChanged()
        onContentYChanged: view.readingChanged()

        TextEdit {
            id: editor
            objectName: "sourceTextEdit"
            x: view.gutter + Theme.paddingSmall
            y: Theme.paddingSmall
            width: Math.max(1, code.width - x - Theme.paddingSmall)
            height: Math.max(code.height - 2 * y, contentHeight)
            color: Theme.primaryColor
            selectionColor: Theme.highlightBackgroundColor
            selectedTextColor: Theme.primaryColor
            font.family: "monospace"
            font.pixelSize: Math.max(8, Math.round(Theme.fontSizeSmall * view.zoom))
            wrapMode: view.wrapLines ? TextEdit.Wrap : TextEdit.NoWrap
            textFormat: TextEdit.PlainText
            readOnly: !view.editing
            selectByMouse: false
            persistentSelection: true
            activeFocusOnPress: false
            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
            onActiveFocusChanged: if (activeFocus && view.editing) Qt.inputMethod.show()
            onTextChanged: {
                view.lastEmptyMatch = null
                lineDelay.restart()
                bracketDelay.restart()
                if (view.live && view.pending && !lintDelay.running)
                    lintDelay.start()
            }
            onCursorPositionChanged: { bracketDelay.restart(); view.readingChanged() }
            Keys.onPressed: {
                if (!(event.modifiers & Qt.ControlModifier))
                    return
                event.accepted = true
                switch (event.key) {
                case Qt.Key_F: view.searchRequested(); break
                case Qt.Key_G: view.lineRequested(); break
                case Qt.Key_S: if (view.editing) view.saveRequested(); break
                case Qt.Key_Z: if (event.modifiers & Qt.ShiftModifier) view.redoText(); else view.undoText(); break
                case Qt.Key_Y: view.redoText(); break
                default: event.accepted = false
                }
            }
            onCursorRectangleChanged: if (activeFocus && view.editing && !codeSelection.dragging) {
                var bottom = cursorRectangle.y + y + cursorRectangle.height + Theme.paddingSmall
                if (bottom > code.contentY + code.height)
                    code.contentY = Math.min(code.contentHeight - code.height, bottom - code.height)
                else if (cursorRectangle.y + y < code.contentY)
                    code.contentY = Math.max(0, cursorRectangle.y)
            }
        }

        Item {
            x: code.contentX
            y: code.contentY
            width: code.width
            height: code.height
            Repeater {
                model: view.indentGuides ? view.shownLines : []
                delegate: Item {
                    id: guides
                    property var positions: view.indentPositions(modelData)
                    y: modelData.top
                    height: modelData.height
                    Repeater {
                        model: guides.positions
                        delegate: Rectangle {
                            x: editor.x + modelData - code.contentX
                            width: 1
                            height: guides.height
                            color: Theme.rgba(Theme.secondaryColor, 0.3)
                        }
                    }
                }
            }
            Repeater {
                model: view.matchingBrackets
                delegate: Rectangle {
                    readonly property rect start: editor.positionToRectangle(modelData)
                    readonly property rect end: editor.positionToRectangle(modelData + 1)
                    x: editor.x + start.x - code.contentX
                    y: editor.y + start.y - code.contentY
                    height: start.height
                    width: Math.max(2, end.x - start.x)
                    color: "transparent"
                    border.color: Theme.highlightColor
                }
            }
        }

        VerticalScrollDecorator {}
    }

    Rectangle {
        width: view.gutter
        height: parent.height
        clip: true
        visible: !view.formatted
        color: Theme.rgba(Theme.primaryColor, 0.085)
        Repeater {
            model: view.shownLines
            delegate: Label {
                width: view.gutter - Theme.paddingSmall
                height: modelData.height
                y: modelData.top
                text: String(modelData.number)
                font: editor.font
                horizontalAlignment: Text.AlignRight
                color: Theme.secondaryColor
            }
        }
    }

    Flickable {
        id: preview
        objectName: "sourcePreview"
        anchors.fill: parent
        visible: view.formatted
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        contentWidth: width
        contentHeight: Math.max(height, rendered.height + 2 * Theme.horizontalPageMargin)
        onMovementEnded: view.snapSection()
        onContentYChanged: view.readingChanged()

        TextEdit {
            id: rendered
            objectName: "markdownPreviewText"
            x: Theme.horizontalPageMargin
            y: Theme.horizontalPageMargin
            width: Math.max(0, preview.width - 2 * x)
            textFormat: TextEdit.RichText
            wrapMode: TextEdit.Wrap
            readOnly: true
            selectByMouse: false
            persistentSelection: true
            activeFocusOnPress: false
            color: Theme.primaryColor
            font.pixelSize: Math.max(8, Math.round(Theme.fontSizeSmall * view.zoom))
            text: view.formatted ? view.document.sourcePreview || "" : ""
        }

        VerticalScrollDecorator {}
    }

    TouchTextSelection {
        id: codeSelection
        anchors.fill: code
        visible: view.live && !view.formatted
        viewport: code
        textItem: editor
        editable: view.editing
        allowBackSwipe: view.allowBackSwipe
        onBackRequested: view.backRequested()
    }

    TouchTextSelection {
        anchors.fill: preview
        visible: view.live && view.formatted
        viewport: preview
        textItem: rendered
        allowBackSwipe: view.allowBackSwipe
        onBackRequested: view.backRequested()
    }
}
