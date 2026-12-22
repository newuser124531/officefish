import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Share 1.0
import OfficeFish 1.0

ApplicationWindow {
    allowedOrientations: Orientation.All
    defaultPageCutoutMode: CutoutMode.AvoidLandscapeCutout
    id: window
    initialPage: libraryPage
    property Item library
    property Item editor
    property var externalFiles: []

    function requestDocument(path, options, continuation) {
        path = office.canonicalLocalPath(path)
        if (!path)
            return
        var route = options || {}
        if (externalFiles.some(function(request) {
            return request.path === path && JSON.stringify(request.options) === JSON.stringify(route)
        }))
            return
        var request = {path: path, options: route}
        if (continuation)
            externalFiles.unshift(request)
        else
            externalFiles.push(request)
        openRequest.restart()
    }

    function closeEditor(item) {
        if (editor !== item)
            return
        editor = null
        if (office && office.document.path && !office.busy)
            office.close()
        openRequest.restart()
    }

    Timer {
        id: openRequest
        interval: 0
        onTriggered: {
            if (!window.externalFiles.length)
                return
            if (window.editor) {
                window.editor.scheduleExternalOpen()
            } else if (!office.busy && !office.document.path && pageStack.currentPage === window.library) {
                window.editor = pageStack.push(mainPage)
                if (window.editor)
                    window.editor.scheduleExternalOpen()
            }
        }
    }

    Connections {
        target: documentActivation
        onDocumentRequested: window.requestDocument(path)
    }

    Connections {
        target: office
        onBusyChanged: if (!office.busy) openRequest.restart()
    }

    Connections {
        target: window.pageStack
        onCurrentPageChanged: openRequest.restart()
    }

    ShareProvider {
        method: "documents"
        onTriggered: {
            for (var i = 0; i < resources.length; ++i) {
                if (resources[i].type === ShareResource.FilePathType) {
                    documentActivation.receiveSharedFile(resources[i].filePath)
                    return
                }
            }
        }
    }

    cover: Component {
        CoverBackground {
            Label {
                anchors.centerIn: parent
                text: "OfficeFish"
            }
        }
    }

    Component {
        id: libraryPage
        LibraryPage {
            id: libraryView
            Component.onCompleted: window.library = libraryView
            onDocumentChosen: window.requestDocument(path, options)
        }
    }

    Component {
        id: mainPage
        Page {
            id: page
            allowedOrientations: Orientation.All
            readonly property var doc: office.document
            readonly property string documentPath: doc.path || ""
            readonly property bool opened: documentPath.length > 0
            readonly property bool sheet: doc.kind === "sheet"
            readonly property bool pdf: doc.kind === "pdf"
            readonly property bool slide: doc.kind === "slide"
            readonly property bool rememberPosition: opened && !sheet && !source
            readonly property bool source: doc.kind === "source"
            readonly property bool markdown: source && doc.formatId === "md"
            readonly property bool modified: !!doc.modified || (source && sourceEditor.pending)
            readonly property string noteDraft: composing && composer.item ? composer.item.draft.trim() : ""
            readonly property bool hasUnsavedChanges: modified || (cellEditing && formulaBar.value !== cellOriginal)
                                                     || noteDraft.length > 0
            property bool codeMode: false
            readonly property bool formatted: markdown && !codeMode
            property Component activePanel: null
            property string panelTitle: ""
            readonly property string sessionId: doc.sessionId || documentPath
            readonly property int pageIndex: source ? sourceEditor.sectionIndex
                                              : sheet ? canvas.sectionIndex : canvas.displayedPage
            readonly property int pageCount: source ? sourceEditor.sectionCount
                                              : sheet ? canvas.sectionCount : doc.pageCount || 0
            readonly property real currentZoom: source ? sourceEditor.zoom : canvas.zoom
            backNavigation: !office.busy && !office.operationPending && !hasUnsavedChanges
                            && !cellEditing && !composing && !activePanel
            Component.onDestruction: {
                persistPosition()
                window.closeEditor(page)
            }
            readonly property real topInset: !isLandscape && Screen.hasCutouts ? Screen.topCutout.height : 0
            readonly property var cursorRect: canvas.caretRect(doc.cursor)
            property string lastCaret: ""
            property bool continuous: true
            property int pagedIndex: 0
            property bool cellEditing: false
            property bool cellCommitPending: false
            property int cellColumn: -1
            property int cellRow: -1
            property int cellSheet: -1
            property string cellOwner: ""
            property string cellOriginal: ""
            property var afterCellCommit: null
            property bool startCellAfterSelection: false
            property int notePageIndex: 0
            property int selectionPage: 0
            readonly property string cellText: doc.cellText === undefined || doc.cellText === null
                                               ? "" : String(doc.cellText)
            readonly property bool composing: editCommand !== ""
            readonly property bool controlsEnabled: opened && !office.busy && !composing && !cellEditing
            readonly property bool canFormat: !source && !pdf && !doc.delimited && !doc.readOnly
            readonly property bool guardedBackSwipe: !backNavigation && !office.busy && !activePanel
                                                       && (hasUnsavedChanges || office.operationPending)
            property bool editing: false
            property string message: ""
            property bool errorMessage: false
            property string editCommand: ""
            property string editTitle: ""
            property bool applyingEdit: false
            property var afterNoteApply: null
            property string checkingExit: ""
            property string exitDestination: ""
            property string exitAfterSave: ""
            property string queuedExit: ""
            property string queuedReopen: ""
            property bool openEditorAfterPoint: false
            property bool placingNote: false
            property real noteX: 0
            property real noteY: 0
            property int selectionStep: 0
            property real selectionX: 0
            property real selectionY: 0
            property bool shareAfterSave: false
            property bool shareWhenActive: false
            property string sharePath: ""
            property string printPath: ""
            property var replacingWith: null
            property var pendingOptions: ({})
            property var replacementAfterSave: null
            property bool saveExternalWhenActive: false
            property var storedPosition: null
            property var pendingRestore: null
            property bool restoreInProgress: false

            function stopComposing() {
                if (composing)
                    Qt.inputMethod.hide()
                editCommand = ""
                applyingEdit = false
                afterNoteApply = null
            }

            function startEditing() {
                if (doc.readOnly)
                    return
                if (!controlsEnabled)
                    return
                editing = true
                selectionStep = 0
                if (source)
                    setFormatted(false)
                if (!sheet && !pdf && !source && doc.cursor && doc.cursor.page === pageIndex)
                    focusDocumentInput()
            }

            function setFormatted(value) {
                if (source) {
                    Qt.inputMethod.commit()
                    sourceEditor.flush()
                    Qt.inputMethod.hide()
                }
                codeMode = !value
            }

            function openPanel(title, panel) {
                stopDocumentInput()
                if (source) {
                    Qt.inputMethod.commit()
                    sourceEditor.flush()
                    Qt.inputMethod.hide()
                }
                panelTitle = title
                activePanel = panel
            }

            function hidePanel() {
                activePanel = null
            }

            function withCommittedCell(action) {
                if (cellEditing)
                    commitCell(action)
                else
                    action()
            }

            function changeSheet(index) {
                if (index === doc.activeSheet)
                    return
                var change = function() {
                    canvas.sheetRange = false
                    canvas.goToStart()
                    office.edit("sheet", [index])
                }
                if (cellEditing && formulaBar.formula) {
                    Qt.inputMethod.commit()
                    change()
                } else if (cellEditing) {
                    commitCell(change)
                } else {
                    change()
                }
            }

            function focusDocumentInput() {
                editorInput.forceActiveFocus()
                Qt.inputMethod.show()
                keyboardTimer.restart()
            }

            function stopDocumentInput() {
                if (editorInput.activeFocus) {
                    Qt.inputMethod.commit()
                    editorInput.focus = false
                    Qt.inputMethod.hide()
                }
            }

            function finishEditing() {
                requestExit("view")
            }

            function leaveEditing() {
                endCell()
                stopDocumentInput()
                stopComposing()
                Qt.inputMethod.hide()
                selectionStep = 0
                openEditorAfterPoint = false
                placingNote = false
                editing = false
            }

            function back() {
                if (activePanel) {
                    hidePanel()
                    return
                }
                if (office.busy)
                    return
                if (placingNote) {
                    placingNote = false
                    return
                }
                requestExit("library")
            }

            function requestExit(destination) {
                if (office.busy || checkingExit)
                    return
                if (!opened) {
                    pageStack.pop()
                    return
                }
                Qt.inputMethod.commit()
                checkingExit = destination
                office.synchronizeInput()
            }

            function showExitChoices(destination) {
                if (!hasUnsavedChanges) {
                    queueExit(destination, "")
                    return
                }
                Qt.inputMethod.hide()
                exitDestination = destination
                openPanel("Save changes?", exitPanel)
            }

            function queueExit(destination, reopenPath) {
                queuedExit = destination
                queuedReopen = reopenPath || ""
                exitTimer.restart()
            }

            function completeExit() {
                if (!queuedExit || office.busy || status !== PageStatus.Active)
                    return
                var destination = queuedExit
                var reopenPath = queuedReopen
                queuedExit = ""
                queuedReopen = ""
                leaveEditing()
                if (destination === "library") {
                    pageStack.pop(window.library)
                } else if (reopenPath) {
                    replacingWith = {path: reopenPath, options: pendingOptions}
                    office.close()
                    externalOpenTimer.restart()
                }
            }

            function saveBeforeExit(destination) {
                if (cellEditing) {
                    commitCell(function() { page.saveBeforeExit(destination) })
                    return
                }
                if (noteDraft) {
                    applyNote(noteDraft, function() { page.saveBeforeExit(destination) })
                    return
                }
                if (doc.copyRequired) {
                    pageStack.push(copyDialog, { exitTarget: destination })
                    return
                }
                exitAfterSave = destination
                saveCurrent()
                if (!office.busy)
                    exitAfterSave = ""
            }

            function resolveExit(choice) {
                var destination = exitDestination
                exitDestination = ""
                hidePanel()
                if (choice === "save")
                    saveBeforeExit(destination)
                else if (choice === "discard")
                    queueExit(destination, destination === "view" ? documentPath : "")
                else if (cellEditing)
                    formulaBar.focusEditor()
                else if (composing && composer.item)
                    composer.item.focusEditor()
            }

            function applyNote(value, continuation) {
                message = ""
                applyingEdit = true
                afterNoteApply = continuation || null
                office.edit(editCommand, editCommand === "notePoint" ? [value, noteX, noteY, notePageIndex] : [value])
            }

            function startComposer(command) {
                if (!editing || !controlsEnabled)
                    return
                stopDocumentInput()
                editTitle = command === "addComment" ? "Add comment"
                    : command === "noteSelection" ? "Note on selection" : "Note on page"
                selectionStep = 0
                editCommand = command
            }

            function startCell(initialValue) {
                if (!editing || !sheet || office.busy || !doc.cellAddress || cellEditing)
                    return
                cellColumn = doc.column
                cellRow = doc.row
                cellSheet = doc.activeSheet
                cellOwner = doc.cellAddress
                cellOriginal = cellText
                cellEditing = true
                if (initialValue !== undefined)
                    formulaBar.replaceValue(initialValue)
                formulaBar.focusEditor()
            }

            function endCell() {
                cellEditing = false
                cellCommitPending = false
                afterCellCommit = null
                formulaBar.endEntry()
                formulaBar.replaceValue(cellText)
            }

            function commitCell(next) {
                if (cellCommitPending || office.busy)
                    return
                Qt.inputMethod.commit()
                if (formulaBar.value === cellOriginal) {
                    endCell()
                    if (next)
                        next()
                    return
                }
                afterCellCommit = next || null
                cellCommitPending = true
                office.edit("cell", [formulaBar.value, cellColumn, cellRow, cellSheet])
            }

            function setContinuous(value) {
                if (continuous === value)
                    return
                var anchor = rememberPosition ? canvas.readingPosition() : null
                if (anchor)
                    pagedIndex = anchor.page
                continuous = value
                if (anchor) {
                    canvas.restoreReadingPosition(anchor)
                    snapshotPosition()
                }
            }

            function chooseReadingMode(value) {
                setContinuous(value)
                if (activePanel === readingModePanel)
                    hidePanel()
            }

            function movePage(index) {
                if (index < 0 || index >= pageCount)
                    return
                if (source)
                    sourceEditor.goToSection(index)
                else if (sheet)
                    canvas.goToSection(index)
                else {
                    pagedIndex = index
                    canvas.goToPage(index)
                }
            }

            function adjustZoom(action) {
                if (action === "in" || action === "out") {
                    var factor = action === "in" ? 1.25 : 0.8
                    if (source)
                        sourceEditor.adjustZoom(sourceEditor.zoom * factor)
                    else
                        canvas.zoomBy(factor)
                } else if (source) {
                    sourceEditor.adjustZoom(1)
                } else if (action === "page") {
                    canvas.fitPage()
                } else if (action === "width") {
                    canvas.fitWidth()
                } else {
                    canvas.resetZoom()
                }
            }

            function renameDocument() {
                if (!opened || office.busy)
                    return
                if (cellEditing) {
                    commitCell(renameDocument)
                    return
                }
                stopDocumentInput()
                Qt.inputMethod.commit()
                pageStack.push(renameDialog)
            }

            function insertFunction() {
                if (!editing || !sheet || office.busy)
                    return
                office.input("functions", [])
                openPanel("Insert function", functionsPanel)
            }

            function cellIndex(edges, position) {
                if (!edges || edges.length < 2 || position < edges[0] || position >= edges[edges.length - 1])
                    return -1
                var first = 0
                var last = edges.length - 1
                while (last - first > 1) {
                    var middle = Math.floor((first + last) / 2)
                    if (edges[middle] <= position)
                        first = middle
                    else
                        last = middle
                }
                return first
            }

            function cellReference(column, row) {
                var letters = ""
                for (var index = column + 1; index > 0; index = Math.floor((index - 1) / 26))
                    letters = String.fromCharCode(65 + (index - 1) % 26) + letters
                return letters + (row + 1)
            }

            function referenceFor(startColumn, startRow, endColumn, endRow) {
                var minColumn = Math.min(startColumn, endColumn)
                var minRow = Math.min(startRow, endRow)
                var maxColumn = Math.max(startColumn, endColumn)
                var maxRow = Math.max(startRow, endRow)
                if (Math.min(minColumn, minRow) < 0)
                    return ""
                var first = cellReference(minColumn, minRow)
                var last = cellReference(maxColumn, maxRow)
                var qualifier = doc.activeSheet === cellSheet ? "" : "'" + doc.sheetName.replace(/'/g, "''") + "'!"
                return qualifier + first + (first === last ? "" : ":" + last)
            }

            function formulaRange(start, end) {
                if (!start || !end || !formulaBar.formula)
                    return
                var address = referenceFor(cellIndex(doc.columnEdges, start.x), cellIndex(doc.rowEdges, start.y),
                                           cellIndex(doc.columnEdges, end.x), cellIndex(doc.rowEdges, end.y))
                if (address)
                    formulaBar.insertReference(address)
            }

            function openNote(id) {
                pageStack.push(notePage, {noteId: id, editingDocument: editing})
            }

            function openComment(id) {
                pageStack.push(notePage, {noteId: id, editingDocument: editing, comment: true,
                    goToComment: function(item) {
                        pageStack.pop(page)
                        if (item.page >= 0) page.movePage(item.page)
                        office.edit("gotoComment", [item.id])
                    }})
            }

            function selectCell(column, row, enter) {
                if (column < 0 || row < 0)
                    return
                if (doc.column === column && doc.row === row) {
                    if (enter)
                        startCell()
                    return
                }
                startCellAfterSelection = enter
                office.edit("selectCells", [column, row, column, row])
            }

            function tapDocument(index, x, y, repeats) {
                if (composing)
                    return
                if (!editing) {
                    if (!sheet && (repeats === 2 || (doc.selection || []).length))
                        office.input("point", [x, y, repeats, index])
                    return
                }
                var column = sheet ? cellIndex(doc.columnEdges, x) : -1
                var row = sheet ? cellIndex(doc.rowEdges, y) : -1
                if (cellEditing && column >= 0 && row >= 0) {
                    if (formulaBar.formula)
                        formulaBar.insertReference(referenceFor(column, row, column, row))
                    else if (column !== cellColumn || row !== cellRow)
                        commitCell(function() { page.selectCell(column, row, false) })
                    return
                }
                if (placingNote) {
                    notePageIndex = index
                    noteX = x
                    noteY = y
                    placingNote = false
                    startComposer("notePoint")
                } else if (selectionStep === 1) {
                    selectionX = x
                    selectionY = y
                    selectionPage = index
                    selectionStep = 2
                } else if (selectionStep === 2) {
                    selectionStep = 0
                    if (sheet) {
                        var firstColumn = cellIndex(doc.columnEdges, selectionX)
                        var firstRow = cellIndex(doc.rowEdges, selectionY)
                        if (Math.min(firstColumn, firstRow, column, row) >= 0)
                            office.edit("selectCells", [firstColumn, firstRow, column, row])
                    } else {
                        office.input("select", [selectionX, selectionY, x, y, selectionPage, index])
                    }
                } else if (sheet) {
                    selectCell(column, row, repeats === 2 || (column === doc.column && row === doc.row))
                } else if (pdf) {
                    openEditorAfterPoint = repeats === 1
                    office.edit("point", [x, y, repeats, index])
                } else {
                    Qt.inputMethod.commit()
                    office.input("point", [x, y, repeats, index])
                    if (repeats === 1)
                        focusDocumentInput()
                }
            }

            function selectWordAt(index, x, y) {
                selectionStep = 0
                if (sheet) {
                    var column = cellIndex(doc.columnEdges, x)
                    var row = cellIndex(doc.rowEdges, y)
                    if (Math.min(column, row) >= 0)
                        office.input("selectCells", [column, row, column, row])
                } else {
                    Qt.inputMethod.commit()
                    office.input("point", [x, y, 2, index])
                }
            }

            function selectDocumentRange(start, end) {
                if (!sheet) {
                    office.input("select", [start.x, start.y, end.x, end.y, start.page, end.page])
                    return
                }
                var c1 = cellIndex(doc.columnEdges, start.x)
                var r1 = cellIndex(doc.rowEdges, start.y)
                var c2 = cellIndex(doc.columnEdges, end.x)
                var r2 = cellIndex(doc.rowEdges, end.y)
                if (Math.min(c1, r1, c2, r2) >= 0)
                    office.input("selectCells", [Math.min(c1, c2), Math.min(r1, r2), Math.max(c1, c2), Math.max(r1, r2)])
            }

            function saveDocument() {
                if (cellEditing) {
                    commitCell(function() { page.saveDocument() })
                    return
                }
                Qt.inputMethod.commit()
                if (!controlsEnabled)
                    return
                if (doc.copyRequired)
                    pageStack.push(copyDialog)
                else
                    saveCurrent()
            }

            function saveCurrent() {
                if (source)
                    office.save(sourceEditor.draft)
                else
                    office.save()
            }

            function openExternalFile(request) {
                if (opened) {
                    replacingWith = request
                    office.close()
                } else {
                    pendingOptions = request.options
                    office.open(request.path, request.options, "")
                }
            }

            function scheduleExternalOpen() {
                externalOpenTimer.restart()
            }

            function processExternalFiles() {
                if (office.busy || status !== PageStatus.Active)
                    return
                var request = replacingWith
                if (request) {
                    replacingWith = null
                    if (!opened)
                        openExternalFile(request)
                    return
                }
                if (activePanel || checkingExit || queuedExit || exitAfterSave || !window.externalFiles.length)
                    return
                request = window.externalFiles.shift()
                if (request.path === documentPath && !request.options.asText && !request.options.askText && !request.options.imported) {
                    externalOpenTimer.restart()
                    return
                }
                if (request.options.askText) {
                    pageStack.push(openText, {path: request.path})
                    return
                }
                var previous = office.preferredOpenOptions(request.path)
                if (!request.options.asText && !request.options.imported && previous.asText)
                    request.options = previous
                var detected = request.options.asText ? {} : office.describeFile(request.path)
                if (detected.table && !request.options.imported) {
                    pageStack.push(tableImport, {path: request.path, defaultDelimiter: detected.delimiter, preferred: previous})
                    return
                }
                Qt.inputMethod.commit()
                if (hasUnsavedChanges || office.operationPending) {
                    pageStack.push(externalOpenDialog, {request: request})
                } else {
                    openExternalFile(request)
                }
            }

            function snapshotPosition() {
                if (!rememberPosition || !opened || restoreInProgress || !canvas.sizes.length)
                    return
                storedPosition = canvas.readingPosition()
                positionTimer.restart()
            }

            function persistPosition() {
                if (storedPosition)
                    office.saveReadingPosition(storedPosition.path, storedPosition)
                storedPosition = null
            }

            function showExport() {
                hidePanel()
                Qt.inputMethod.commit()
                var name = doc.name || "Document"
                var dot = name.lastIndexOf(".")
                pageStack.push(exportPage, {
                    folder: office.containingFolder(documentPath),
                    basename: (dot > 0 ? name.slice(0, dot) : name) + "-export",
                    paginated: !source && !sheet,
                    currentPage: sheet ? 0 : pageIndex,
                    pageCount: sheet ? 1 : pageCount,
                    draft: source ? sourceEditor.draft : undefined
                })
            }

            function shareFile(path) {
                sharePath = path
                shareWhenActive = status !== PageStatus.Active
                if (!shareWhenActive)
                    shareAction.trigger()
            }

            function requestShare() {
                if (!controlsEnabled)
                    return
                if (!modified) {
                    shareFile(documentPath)
                } else if (doc.copyRequired) {
                    pageStack.push(copyDialog, { forSharing: true })
                } else {
                    pageStack.push(shareDialog)
                }
            }

            function requestPrint() {
                Qt.inputMethod.commit()
                if (source)
                    office.printDocument(sourceEditor.draft)
                else
                    office.printDocument()
            }

            Keys.onEscapePressed: if (opened || activePanel) {
                back()
                event.accepted = true
            }

            onSessionIdChanged: {
                persistPosition()
                pendingRestore = null
                restoreInProgress = !!doc.path && doc.kind !== "sheet" && doc.kind !== "source"
                hidePanel()
                codeMode = false
                if (sourceEditor)
                    sourceEditor.wrapLines = true
                stopComposing()
                stopDocumentInput()
                endCell()
                pagedIndex = 0
                continuous = doc.kind !== "slide"
                editing = false
                selectionStep = 0
                openEditorAfterPoint = false
                placingNote = false
                shareAfterSave = false
                shareWhenActive = false
                sharePath = ""
                if (canvas) {
                    canvas.sheetRange = false
                    canvas.resetZoom()
                }
                if (sourceEditor)
                    sourceEditor.adjustZoom(1)
                if (restoreInProgress) {
                    pendingRestore = office.readingPosition(documentPath)
                    restorePosition.restart()
                }
            }

            Timer { id: positionTimer; interval: 180; onTriggered: page.persistPosition() }
            Timer {
                id: restorePosition
                interval: 0
                onTriggered: {
                    var position = page.pendingRestore
                    if (canvas.sizes.length && position && position.page !== undefined) {
                        page.continuous = !!position.continuous
                        page.movePage(Math.max(0, Math.min(page.pageCount - 1, position.page)))
                        canvas.restoreReadingPosition(position)
                    } else if (page.slide) {
                        canvas.fitPage()
                    }
                    page.pendingRestore = null
                    page.restoreInProgress = false
                }
            }

            onCellTextChanged: if (!cellEditing) formulaBar.replaceValue(cellText)
            onActivePanelChanged: if (!activePanel) externalOpenTimer.restart()

            onCursorRectChanged: {
                var cursor = doc.cursor
                if (!cursor || !editorInput.activeFocus || canvas.pressPoint || canvas.draggingHandle >= 0)
                    return
                var signature = cursor.page + "/" + cursor.x1 + "/" + cursor.y1
                if (signature !== lastCaret) {
                    lastCaret = signature
                    if (!continuous && cursor.page !== pagedIndex)
                        movePage(cursor.page)
                    caretTimer.restart()
                }
            }

            onStatusChanged: {
                if (status === PageStatus.Inactive && pageStack.currentPage === window.library)
                    window.closeEditor(page)
                if (status !== PageStatus.Active)
                    return
                exitTimer.restart()
                externalOpenTimer.restart()
                if (saveExternalWhenActive) {
                    saveExternalWhenActive = false
                    saveBeforeExit("external")
                }
                if (shareWhenActive && sharePath) {
                    shareWhenActive = false
                    shareAction.trigger()
                }
            }

            Timer {
                id: externalOpenTimer
                interval: 0
                onTriggered: page.processExternalFiles()
            }

            Timer { id: exitTimer; interval: 0; onTriggered: page.completeExit() }

            Connections {
                target: office

                onBusyChanged: {
                    if (office.busy)
                        page.message = ""
                    else {
                        exitTimer.restart()
                        externalOpenTimer.restart()
                    }
                }

                onNotice: {
                    page.message = message
                    page.errorMessage = error
                    if (!error)
                        clearNotice.restart()
                }

                onOperationCompleted: {
                    if (page.checkingExit) {
                        var destination = page.checkingExit
                        page.checkingExit = ""
                        if (!error)
                            page.showExitChoices(destination)
                    } else if (page.cellCommitPending) {
                        page.cellCommitPending = false
                        if (!error) {
                            var continuation = page.afterCellCommit
                            page.endCell()
                            if (continuation)
                                continuation()
                        } else {
                            formulaBar.focusEditor()
                        }
                    } else if (page.startCellAfterSelection) {
                        page.startCellAfterSelection = false
                        if (!error)
                            page.startCell()
                    } else if (page.applyingEdit) {
                        var next = page.afterNoteApply
                        page.applyingEdit = false
                        page.afterNoteApply = null
                        if (!error) {
                            page.stopComposing()
                            if (next)
                                next()
                        } else if (composer.item) {
                            composer.item.focusEditor()
                        }
                    } else if (page.openEditorAfterPoint) {
                        page.openEditorAfterPoint = false
                        if (!error) {
                            var selectedNote = page.pdf && (page.doc.notes || []).some(function(note) {
                                return note.id === page.doc.pdfNoteId
                            })
                            if (selectedNote)
                                page.openNote(page.doc.pdfNoteId)
                            else if (page.doc.pdfTextBox)
                                page.focusDocumentInput()
                        }
                    }
                    if (error) {
                        page.replacementAfterSave = null
                        page.shareAfterSave = false
                        page.exitAfterSave = ""
                    }
                }

                onPasswordNeeded: pageStack.push(passwordDialog, {path: path, retry: retry})

                onFileSaved: {
                    if (page.exitAfterSave === "external" && page.replacementAfterSave) {
                        var request = page.replacementAfterSave
                        page.replacementAfterSave = null
                        page.exitAfterSave = ""
                        page.openExternalFile(request)
                    } else if (page.exitAfterSave) {
                        var destination = page.exitAfterSave
                        page.exitAfterSave = ""
                        page.queueExit(destination, page.doc.copyRequired && destination === "view" ? path : "")
                    }
                    if (page.shareAfterSave) {
                        page.shareAfterSave = false
                        page.shareFile(path)
                    }
                }

                onPrintReady: {
                    page.printPath = path
                    printAction.trigger()
                }
            }

            Timer {
                id: keyboardTimer
                interval: 60
                onTriggered: if (editorInput.activeFocus) Qt.inputMethod.show()
            }

            Timer {
                id: caretTimer
                interval: 25
                onTriggered: if (editorInput.activeFocus && !canvas.pressPoint && canvas.draggingHandle < 0)
                    canvas.revealCaret(page.doc.cursor)
            }

            Timer {
                id: clearNotice
                interval: 2800
                onTriggered: if (!page.errorMessage) page.message = ""
            }

            ShareAction {
                id: shareAction
                title: "Share document"
                resources: page.sharePath ? [page.sharePath] : []
            }

            ShareAction {
                id: printAction
                title: "Print PDF"
                mimeType: "application/pdf"
                resources: page.printPath ? [page.printPath] : []
            }

            Component { id: formatPage; FormatPage {} }
            Component {
                id: toolsPage
                ToolsPage {
                    chooseFunction: page.insertFunction
                    chooseSelection: function() { page.selectionStep = 1 }
                    onDismiss: page.hidePanel()
                }
            }
            Component { id: notesPage; PdfNotesPage { openNote: page.openNote } }
            Component { id: commentsPage; PdfNotesPage { comments: true; openNote: page.openComment } }
            Component { id: notePage; PdfNotePage {} }
            Component { id: documentSearch; SearchPage { showMatch: page.movePage } }
            Component {
                id: functionsPanel
                Item {
                    implicitHeight: Math.min(Theme.itemSizeSmall * 7, page.height * 0.7)
                    TextField {
                        id: findFunction
                        width: parent.width
                        placeholderText: "Find a function"
                        label: "Find a function"
                        softwareInputPanelEnabled: true
                    }
                    SilicaListView {
                        width: parent.width
                        anchors.top: findFunction.bottom
                        anchors.bottom: parent.bottom
                        clip: true
                        model: (page.doc.details && page.doc.details.functions || []).filter(function(item) {
                            var name = item.label || item
                            return !findFunction.text || String(name).toLowerCase().indexOf(findFunction.text.toLowerCase()) >= 0
                        })
                        delegate: ToolRow {
                            readonly property string functionName: String(modelData.value || modelData)
                            title: String(modelData.label || modelData)
                            onClicked: {
                                page.hidePanel()
                                if (page.cellEditing)
                                    formulaBar.insertFunction(functionName)
                                else
                                    page.startCell("=" + functionName + "(")
                            }
                        }
                        VerticalScrollDecorator {}
                    }
                }
            }

            Component {
                id: renameDialog
                Dialog {
                    id: renamePage
                    readonly property int dot: (page.doc.name || "").lastIndexOf(".")
                    readonly property string suffix: dot > 0 ? page.doc.name.slice(dot) : ""
                    canAccept: basename.text.trim().length > 0 && !/[/\r\n]/.test(basename.text)
                    onAccepted: {
                        var name = basename.text.trim()
                        if (suffix && name.toLowerCase().slice(-suffix.length) !== suffix.toLowerCase())
                            name += suffix
                        office.renameDocument(name)
                    }
                    onStatusChanged: if (status === PageStatus.Active) {
                        basename.forceActiveFocus()
                        basename.selectAll()
                        Qt.inputMethod.show()
                    }
                    Column {
                        width: parent.width
                        DialogHeader { title: "Rename document"; acceptText: "Rename" }
                        TextField {
                            id: basename
                            width: parent.width
                            label: "Name"
                            text: renamePage.dot > 0 ? page.doc.name.slice(0, renamePage.dot) : page.doc.name
                            inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                        }
                    }
                }
            }

            Component {
                id: copyDialog
                Dialog {
                    id: copyPage
                    property bool forSharing: false
                    property string exitTarget: ""
                    readonly property string filename: basename.text.trim()
                    allowedOrientations: Orientation.All
                    canAccept: filename.length > 0 && filename.indexOf("/") === -1
                               && filename.indexOf("\n") === -1 && filename.indexOf("\r") === -1
                               && (!page.doc.saveFormat || filename.toLowerCase().slice(-page.doc.saveFormat.length - 1)
                                  === "." + page.doc.saveFormat)

                    onAccepted: {
                        page.shareAfterSave = forSharing
                        page.exitAfterSave = exitTarget
                        if (page.source)
                            office.saveCopy(filename, sourceEditor.draft)
                        else
                            office.saveCopy(filename)
                        if (!office.busy) {
                            page.shareAfterSave = false
                            page.exitAfterSave = ""
                        }
                    }

                    Timer {
                        id: copyFocus
                        interval: 80
                        onTriggered: {
                            if (copyPage.status === PageStatus.Active) {
                                basename.forceActiveFocus()
                                Qt.inputMethod.show()
                            }
                        }
                    }
                    onStatusChanged: if (status === PageStatus.Active) copyFocus.start()

                    SilicaFlickable {
                        anchors.fill: parent
                        contentHeight: copyBody.height
                        Column {
                            id: copyBody
                            width: parent.width
                            DialogHeader {
                                title: copyPage.forSharing ? "Share a copy" : "Save a copy"
                                acceptText: "Save"
                            }
                            TextField {
                                id: basename
                                width: parent.width
                                label: "Filename in the original folder"
                                text: page.doc.suggestedCopyName || ""
                                softwareInputPanelEnabled: true
                                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                            }
                        }
                    }
                }
            }

            Component {
                id: shareDialog
                Dialog {
                    allowedOrientations: Orientation.All
                    onAccepted: {
                        page.shareAfterSave = true
                        page.saveCurrent()
                    }
                    Column {
                        width: parent.width
                        DialogHeader { title: "Save and share"; acceptText: "Save" }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.WordWrap
                            text: "Save your changes to the document before sharing it."
                        }
                    }
                }
            }

            Component {
                id: exitPanel
                Column {
                    ToolRow {
                        objectName: "saveAndLeave"
                        title: page.doc.copyRequired ? "Save a copy" : "Save"
                        onClicked: page.resolveExit("save")
                    }
                    ToolRow { objectName: "discardAndLeave"; title: "Discard"; onClicked: page.resolveExit("discard") }
                    ToolRow { objectName: "cancelLeave"; title: "Cancel"; onClicked: page.resolveExit("cancel") }
                }
            }

            Component {
                id: openText
                OpenTextDialog { onChosen: window.requestDocument(path, options, true) }
            }
            Component {
                id: tableImport
                ImportTableDialog { onChosen: window.requestDocument(path, options, true) }
            }
            Component {
                id: exportPage
                ExportPage { onExported: if (share) page.shareFile(path) }
            }
            Component {
                id: passwordDialog
                Dialog {
                    id: passwordPrompt
                    property string path
                    property bool retry
                    allowedOrientations: Orientation.All
                    canAccept: secret.text.length > 0
                    onAccepted: {
                        office.open(path, page.pendingOptions, secret.text)
                        secret.text = ""
                    }
                    Column {
                        width: parent.width
                        DialogHeader { title: "Document password"; acceptText: "Open" }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.Wrap
                            text: passwordPrompt.retry ? "That password did not unlock the file." : "This document is protected."
                        }
                        TextField {
                            id: secret
                            width: parent.width
                            label: "Password"
                            echoMode: TextInput.Password
                            inputMethodHints: Qt.ImhHiddenText | Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase
                        }
                    }
                }
            }
            Component {
                id: externalOpenDialog
                Page {
                    id: incoming
                    allowedOrientations: Orientation.All
                    property var request
                    Column {
                        width: parent.width
                        PageHeader { title: "Open another file?" }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            text: incoming.request.path.slice(incoming.request.path.lastIndexOf("/") + 1)
                            textFormat: Text.PlainText
                            wrapMode: Text.Wrap
                        }
                        ToolRow {
                            title: page.doc.copyRequired ? "Save a copy and open" : "Save changes and open"
                            visible: page.hasUnsavedChanges
                            onClicked: {
                                page.replacementAfterSave = incoming.request
                                page.saveExternalWhenActive = true
                                pageStack.pop()
                            }
                        }
                        ToolRow {
                            title: "Open and discard changes"
                            onClicked: {
                                var next = incoming.request
                                pageStack.pop()
                                page.openExternalFile(next)
                            }
                        }
                        ToolRow { title: "Cancel"; onClicked: pageStack.pop() }
                    }
                }
            }

            Component {
                id: pdfPageDialog
                Dialog {
                    allowedOrientations: Orientation.All
                    onAccepted: office.edit("pdfPage", [canvas.displayedPage])
                    Column {
                        width: parent.width
                        DialogHeader { title: "Edit PDF page"; acceptText: "Convert page" }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.WordWrap
                            text: "Converting this page to editable objects may change its fonts or layout."
                        }
                    }
                }
            }

            Component {
                id: sheetPicker
                ChoicePage {
                    title: "Sheets"
                    choices: (page.doc.sheets || []).map(function(sheet, index) {
                        return {label:sheet.name, value:index, hidden:!!sheet.hidden}
                    }).filter(function(sheet) { return !sheet.hidden })
                    currentValue: page.doc.activeSheet
                    choose: page.changeSheet
                }
            }

            Component {
                id: pageJump
                Dialog {
                    id: jumpDialog
                    allowedOrientations: Orientation.All
                    canAccept: /^[1-9][0-9]*$/.test(numberField.text)
                               && Number(numberField.text) <= (page.pageCount)
                    onAccepted: page.movePage(Number(numberField.text) - 1)

                    Timer {
                        id: focusNumber
                        interval: 80
                        onTriggered: if (jumpDialog.status === PageStatus.Active) {
                            numberField.forceActiveFocus()
                            numberField.selectAll()
                            Qt.inputMethod.show()
                        }
                    }
                    onStatusChanged: if (status === PageStatus.Active) focusNumber.restart()
                    Column {
                        width: parent.width
                        DialogHeader {
                            title: "Go to page"
                            acceptText: "Go"
                        }
                        TextField {
                            id: numberField
                            objectName: "pageNumberInput"
                            width: parent.width
                            text: String(page.pageIndex + 1)
                            label: "Page number between 1 and " + page.pageCount
                            inputMethodHints: Qt.ImhDigitsOnly
                            softwareInputPanelEnabled: true
                            validator: IntValidator { bottom: 1; top: Math.max(1, page.pageCount) }
                            EnterKey.enabled: jumpDialog.canAccept
                            EnterKey.iconSource: "image://theme/icon-m-enter-accept"
                            EnterKey.onClicked: jumpDialog.accept()
                            Keys.onReturnPressed: if (jumpDialog.canAccept) jumpDialog.accept()
                        }
                    }
                }
            }

            Component {
                id: diagnosticsPanel
                SilicaListView {
                    objectName: "sourceDiagnostics"
                    implicitHeight: Math.max(Theme.itemSizeSmall, contentHeight)
                    clip: true
                    model: page.doc.sourceIssues || []
                    header: Label {
                        x: Theme.horizontalPageMargin
                        width: parent.width - 2 * x
                        height: visible ? Theme.itemSizeSmall : 0
                        visible: !(page.doc.sourceIssues || []).length
                        text: "No issues found"
                        verticalAlignment: Text.AlignVCenter
                        color: Theme.secondaryColor
                    }
                    delegate: ToolRow {
                        width: ListView.view.width
                        title: modelData.message
                        detail: "Line " + modelData.line
                        onClicked: {
                            var line = modelData.line
                            page.hidePanel()
                            page.setFormatted(false)
                            sourceEditor.goToLine(line)
                        }
                    }
                    VerticalScrollDecorator {}
                }
            }

            Column {
                id: documentHeader
                anchors.top: parent.top
                anchors.topMargin: page.topInset
                width: parent.width
                visible: page.opened
                z: 2

                Item {
                    id: titleRow
                    width: parent.width
                    height: Math.max(Theme.itemSizeSmall, titleText.implicitHeight + 2 * Theme.paddingSmall)

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.rgba(Theme.primaryColor, 0.045)
                    }

                    IconButton {
                        id: closeButton
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        width: Theme.itemSizeExtraSmall
                        height: parent.height
                        icon.source: "image://theme/icon-m-left"
                        Accessible.name: "Back"
                        enabled: !office.busy
                        onClicked: page.back()
                    }

                    Column {
                        id: titleText
                        anchors.left: closeButton.right
                        anchors.right: titleActions.left
                        anchors.rightMargin: Theme.paddingSmall
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.paddingSmall / 3

                        Label {
                            width: parent.width
                            font.pixelSize: Theme.fontSizeMedium
                            font.bold: true
                            text: page.doc.name || ""
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignRight
                            elide: Text.ElideMiddle
                        }
                        Label {
                            width: parent.width
                            font.pixelSize: Theme.fontSizeExtraSmall
                            horizontalAlignment: Text.AlignRight
                            color: page.modified ? Theme.highlightColor : Theme.secondaryColor
                            text: page.modified ? "Unsaved changes"
                                  : page.editing ? "Editing" : (page.doc.format || "").toUpperCase()
                            elide: Text.ElideRight
                        }
                    }

                    BackgroundItem {
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        anchors.left: titleText.left
                        anchors.right: titleText.right
                        enabled: !office.busy
                        Accessible.name: "Rename " + (page.doc.name || "document")
                        Accessible.role: Accessible.Button
                        onClicked: page.renameDocument()
                    }

                    Row {
                        id: titleActions
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.paddingSmall
                        anchors.verticalCenter: parent.verticalCenter

                        CompactButton {
                            objectName: "finishEditing"
                            text: "Done"
                            visible: page.editing && !page.composing
                            enabled: !office.busy
                            onClicked: page.finishEditing()
                        }
                        IconButton {
                            width: Theme.itemSizeExtraSmall
                            height: Theme.itemSizeExtraSmall
                            icon.source: "image://theme/icon-m-top-menu"
                            Accessible.name: "Document options"
                            visible: !page.composing
                            enabled: !office.busy && !page.composing
                            onClicked: page.withCommittedCell(function() { page.openPanel("Document options", documentOptions) })
                        }
                    }
                }

                Rectangle {
                    width: parent.width
                    height: 1
                    color: Theme.rgba(Theme.primaryColor, 0.16)
                }

                PageRail {
                    id: navigationBar
                    visible: page.opened && !page.composing && page.pageCount > 0
                    index: page.pageIndex
                    count: page.pageCount
                    zoomPercent: Math.round(page.currentZoom * 100)
                    scrolling: page.continuous
                    ready: !office.busy
                    onNavigate: page.movePage(index)
                    onJump: {
                        page.stopDocumentInput()
                        pageStack.push(pageJump)
                    }
                    onChooseMode: page.withCommittedCell(function() { page.openPanel("Reading mode", readingModePanel) })
                    onZoomAction: page.adjustZoom(action)
                }

                Row {
                    width: parent.width
                    visible: page.markdown
                    height: visible ? Theme.itemSizeExtraSmall : 0
                    CompactButton {
                        width: parent.width / 2
                        text: "Code"
                        primary: !page.formatted
                        onClicked: page.setFormatted(false)
                    }
                    CompactButton {
                        width: parent.width / 2
                        text: "Formatted"
                        primary: page.formatted
                        onClicked: page.setFormatted(true)
                    }
                }

                FormulaBar {
                    id: formulaBar
                    width: parent.width
                    visible: page.opened && page.sheet
                    height: visible ? Theme.itemSizeExtraSmall : 0
                    editable: page.editing
                    address: page.cellEditing ? page.cellOwner : page.doc.cellAddress || ""
                    entering: page.cellEditing
                    working: office.busy
                    onBegin: page.startCell()
                    onAccept: page.commitCell()
                    onCancel: page.endCell()
                    onFunctions: page.insertFunction()
                }

                Loader {
                    id: composer
                    width: parent.width
                    active: page.composing
                    sourceComponent: InlineEditor {
                        heading: page.editTitle
                        working: office.busy
                        onApplied: page.applyNote(value, null)
                        onCancelled: page.stopComposing()
                    }
                }
            }

            Component {
                id: readingModes
                Column {
                    ToolRow {
                        objectName: "continuousReadingMode"
                        title: "Continuous scrolling"
                        selected: page.continuous
                        Accessible.checkable: true
                        detail: selected ? "Current" : ""
                        onClicked: page.chooseReadingMode(true)
                    }
                    ToolRow {
                        objectName: "pagedReadingMode"
                        title: "Page by page"
                        selected: !page.continuous
                        Accessible.checkable: true
                        detail: selected ? "Current" : ""
                        onClicked: page.chooseReadingMode(false)
                    }
                }
            }

            Component {
                id: readingModePanel
                SilicaFlickable {
                    implicitHeight: choices.implicitHeight
                    clip: true
                    contentHeight: choices.height
                    Loader { id: choices; width: parent.width; sourceComponent: readingModes }
                }
            }

            Component {
                id: documentOptions
                Item {
                    implicitHeight: options.height + Theme.paddingMedium
                    function invoke(action) {
                        page.hidePanel()
                        action()
                    }
                    SilicaFlickable {
                        anchors.fill: parent
                        clip: true
                        contentHeight: options.height + Theme.paddingMedium
                        Column {
                            id: options
                            width: parent.width
                            SectionTitle { text: "Reading mode" }
                            Loader { width: parent.width; sourceComponent: readingModes }
                            SectionTitle { text: "File" }
                            ToolRow {
                                title: "Save a copy"
                                visible: !page.doc.readOnly
                                onClicked: pageStack.push(copyDialog)
                            }
                            ToolRow {
                                title: "Share"
                                onClicked: invoke(page.requestShare)
                            }
                            ToolRow {
                                title: "Export"
                                onClicked: invoke(page.showExport)
                            }
                            ToolRow {
                                title: "Open as text"
                                visible: page.doc.delimited
                                onClicked: invoke(function() { pageStack.push(openText, {path: page.documentPath}) })
                            }
                            ToolRow {
                                title: "Print"
                                onClicked: invoke(page.requestPrint)
                            }
                            SectionTitle { text: "View" }
                            ToolRow {
                                title: "Go to page"
                                enabled: page.pageCount > 0
                                onClicked: invoke(function() { pageStack.push(pageJump) })
                            }
                            ToolRow { title: "Zoom in"; onClicked: invoke(function() { page.adjustZoom("in") }) }
                            ToolRow { title: "Zoom out"; onClicked: invoke(function() { page.adjustZoom("out") }) }
                            ToolRow { title: "Reset zoom"; onClicked: invoke(function() { page.adjustZoom("reset") }) }
                            ToolRow { title: "Fit to width"; onClicked: invoke(function() { page.adjustZoom("width") }) }
                            ToolRow {
                                title: page.editing ? "Find and replace" : "Find text"
                                visible: page.doc.kind === "word"
                                onClicked: invoke(function() {
                                    pageStack.push(documentSearch, {replaceAllowed: page.editing})
                                })
                            }
                            ToolRow {
                                title: page.editing ? "Find and replace" : "Find text"
                                visible: page.source
                                onClicked: invoke(function() {
                                    page.setFormatted(false)
                                    page.openPanel(page.editing ? "Find and replace" : "Find text", sourceFind)
                                })
                            }
                            ToolRow {
                                title: "Wrap lines"
                                detail: sourceEditor.wrapLines ? "On" : "Off"
                                visible: page.source
                                onClicked: sourceEditor.wrapLines = !sourceEditor.wrapLines
                            }
                            ToolRow {
                                title: "Text encoding"
                                detail: page.doc.encoding || ""
                                visible: page.source
                                onClicked: invoke(function() { pageStack.push(openText, {path: page.documentPath}) })
                            }
                            ToolRow {
                                title: "Open as table"
                                visible: page.source && office.describeFile(page.documentPath).table === true
                                onClicked: invoke(function() {
                                    var format = office.describeFile(page.documentPath)
                                    pageStack.push(tableImport, {path: page.documentPath, defaultDelimiter: format.delimiter})
                                })
                            }
                            ToolRow {
                                title: "Source syntax"
                                detail: (office.grammars().filter(function(choice) {
                                    return choice.value === (page.doc.sourceGrammarOverride || "")
                                })[0] || {}).label || ""
                                visible: page.source
                                onClicked: invoke(function() {
                                    pageStack.push(sourceSyntax, {choices: office.grammars(),
                                        currentValue: page.doc.sourceGrammarOverride || ""})
                                })
                            }
                            ToolRow {
                                title: "Indent JSON"
                                visible: page.source && page.editing && page.doc.sourceGrammar === "json"
                                onClicked: invoke(sourceEditor.formatJson)
                            }
                            ToolRow {
                                title: "Diagnostics"
                                visible: page.source
                                onClicked: page.openPanel("Diagnostics", diagnosticsPanel)
                            }
                            ToolRow {
                                title: "Source outline"
                                visible: page.source && (page.doc.sourceStructure || []).length > 0
                                onClicked: pageStack.push(sourceOutline)
                            }
                            SectionTitle { text: "Editing"; visible: page.editing }
                            ToolRow {
                                title: "Undo"
                                visible: page.editing
                                enabled: page.source ? sourceEditor.canUndo : !!page.doc.canUndo
                                onClicked: invoke(function() {
                                    if (page.source) sourceEditor.undoText()
                                    else office.edit("undo", [])
                                })
                            }
                            ToolRow {
                                title: "Redo"
                                visible: page.editing
                                enabled: page.source ? sourceEditor.canRedo : !!page.doc.canRedo
                                onClicked: invoke(function() {
                                    if (page.source) sourceEditor.redoText()
                                    else office.edit("redo", [])
                                })
                            }
                            ToolRow {
                                title: "PDF notes"
                                visible: page.pdf
                                onClicked: pageStack.push(notesPage)
                            }
                            ToolRow {
                                title: "Comments"
                                visible: !!page.doc.wordComments
                                onClicked: invoke(function() { pageStack.push(commentsPage) })
                            }
                            ToolRow {
                                title: "Add comment"
                                visible: page.editing && !!page.doc.wordComments
                                onClicked: invoke(function() { page.startComposer("addComment") })
                            }
                            ToolRow {
                                title: "Select PDF text"
                                visible: page.pdf && page.editing
                                onClicked: invoke(function() { page.selectionStep = 1 })
                            }
                            ToolRow {
                                title: "Note on selection"
                                visible: page.pdf && page.editing
                                enabled: !!page.doc.pdfTextSelected
                                onClicked: invoke(function() { page.startComposer("noteSelection") })
                            }
                            ToolRow {
                                title: "Highlight selection"
                                visible: page.pdf && page.editing
                                enabled: !!page.doc.pdfTextSelected
                                onClicked: invoke(function() { office.edit("highlight", []) })
                            }
                            ToolRow {
                                title: "Edit PDF page"
                                visible: page.pdf && page.editing
                                onClicked: pageStack.push(pdfPageDialog)
                            }
                        }
                        VerticalScrollDecorator {}
                    }
                }
            }

            DocumentCanvas {
                id: canvas
                anchors.top: documentHeader.bottom
                anchors.bottom: documentFooter.top
                width: parent.width
                visible: page.opened && !page.source
                current: visible && page.status === PageStatus.Active
                document: page.doc
                sheet: page.sheet
                slide: page.slide
                formulaSelecting: formulaBar.formula
                editing: page.editing
                continuous: page.continuous
                pagedIndex: page.pagedIndex
                canPoint: page.editing && !office.busy && !page.composing
                canSelect: page.opened && !office.busy && !page.composing && !page.cellEditing
                           && !page.placingNote && !page.slide && (!page.sheet || page.editing)
                allowBackSwipe: page.guardedBackSwipe
                onTapped: page.tapDocument(pageNumber, xMm, yMm, 1)
                onDoubleTapped: if (!page.cellEditing) page.tapDocument(pageNumber, xMm, yMm, 2)
                onHeld: page.selectWordAt(pageNumber, xMm, yMm)
                onRangeSelected: page.selectDocumentRange(start, end)
                onFormulaReference: page.formulaRange(start, end)
                onReadingChanged: page.snapshotPosition()
                onSlideSwipe: if (page.slide) page.movePage(page.pageIndex + direction)
                onBackRequested: page.back()
                onHeightChanged: if (editorInput.activeFocus) caretTimer.restart()
            }

            DocumentInput {
                id: editorInput
                objectName: "documentInput"
                x: canvas.x + page.cursorRect.x
                y: canvas.y + page.cursorRect.y
                width: page.cursorRect.width
                height: page.cursorRect.height
                enabled: page.opened && page.editing && !page.sheet && !page.source && !page.composing
                         && (!page.pdf || !!page.doc.pdfTextBox)
                onCommitted: office.input("typeText", [text])
                onEditingKey: office.input("inputKey", [code, shift, control])

                Label {
                    visible: editorInput.activeFocus && editorInput.preedit.length > 0
                    text: editorInput.preedit
                    textFormat: Text.PlainText
                    font.underline: true
                    font.pixelSize: Math.min(Theme.fontSizeSmall, editorInput.height)
                    color: "#007d73"
                }
            }

            SourceEditor {
                id: sourceEditor
                anchors.top: documentHeader.bottom
                anchors.bottom: documentFooter.top
                width: parent.width
                visible: page.opened && page.source
                live: page.opened && page.source
                editing: page.editing
                formatted: page.formatted
                continuous: page.continuous
                allowBackSwipe: page.guardedBackSwipe
                document: page.doc
                onTextUpdate: office.input("sourceText", [value])
                onBackRequested: page.back()
            }

            Column {
                id: documentFooter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.paddingSmall
                width: parent.width

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    visible: (!page.opened && office.busy) || !!page.message || page.selectionStep > 0 || page.placingNote
                    color: !office.busy && page.errorMessage ? Theme.errorColor : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: !page.opened && office.busy ? "Opening…"
                          : page.placingNote ? "Tap the page to place the note"
                          : page.selectionStep === 1 ? "Long-press or tap the start of the selection"
                          : page.selectionStep === 2 ? "Tap the end of the selection" : page.message
                    textFormat: Text.PlainText
                    wrapMode: Text.WordWrap
                }

                Item {
                    width: parent.width
                    height: visible ? Theme.itemSizeExtraSmall : 0
                    visible: page.opened && page.sheet && !page.doc.delimited && !page.composing

                    SilicaListView {
                        id: sheetTabs
                        objectName: "sheetTabs"
                        anchors.fill: parent
                        anchors.leftMargin: Theme.horizontalPageMargin
                        anchors.rightMargin: sheetListButton.width + Theme.paddingSmall
                        orientation: ListView.Horizontal
                        clip: true
                        model: page.doc.sheets || []
                        currentIndex: page.doc.activeSheet === undefined ? -1 : page.doc.activeSheet
                        onCurrentIndexChanged: if (currentIndex >= 0) positionViewAtIndex(currentIndex, ListView.Contain)
                        delegate: CompactButton {
                            primary: index === page.doc.activeSheet
                            visible: !modelData.hidden
                            width: visible ? Math.min(implicitWidth, sheetTabs.width * 0.8) : 0
                            text: modelData.name
                            enabled: !office.busy
                            onClicked: page.changeSheet(index)
                        }
                    }
                    CompactButton {
                        id: sheetListButton
                        anchors.right: parent.right
                        anchors.rightMargin: Theme.paddingSmall
                        width: Theme.itemSizeExtraSmall
                        text: "▾"
                        labelSize: Theme.fontSizeLarge
                        Accessible.name: "Show all sheets"
                        enabled: !office.busy
                        onClicked: pageStack.push(sheetPicker)
                    }
                }

                Row {
                    width: parent.width
                    visible: page.slide
                    CompactButton {
                        width: parent.width / 2
                        text: "Slides"
                        onClicked: pageStack.push(slidesPage, {currentSlide: page.pageIndex})
                    }
                    CompactButton {
                        width: parent.width / 2
                        text: "Speaker notes"
                        enabled: !!((page.doc.slides || [])[page.pageIndex] || {}).notes
                        onClicked: page.openPanel("Speaker notes", speakerNotes)
                    }
                }

                Item {
                    id: lowerActions
                    width: parent.width
                    height: actionBar.visible ? actionBar.implicitHeight : 0
                }
            }

            DocumentActions {
                id: actionBar
                parent: lowerActions
                width: parent.width
                visible: page.opened && !page.composing && !page.doc.readOnly
                editing: page.editing
                ready: page.opened && !office.busy && !page.composing && !page.doc.readOnly
                canSave: page.opened && !office.busy
                source: page.source
                pdf: page.pdf
                formatting: page.canFormat
                placingNote: page.placingNote
                selectionNote: !!page.doc.pdfTextSelected
                saveText: page.doc.copyRequired ? "Save copy" : "Save"
                format: page.doc.formatting || ({})
                canUndo: !!page.doc.canUndo
                canRedo: !!page.doc.canRedo
                issueCount: (page.doc.sourceIssues || []).length
                onEdit: page.startEditing()
                onSave: page.saveDocument()
                onTools: page.withCommittedCell(function() {
                    page.openPanel(page.sheet ? "Spreadsheet tools" : "Document tools", toolsPage)
                })
                onShowFormat: page.withCommittedCell(function() { page.openPanel("Format", formatPage) })
                onShowNotes: pageStack.push(notesPage)
                onPlaceNote: {
                    page.stopDocumentInput()
                    page.selectionStep = 0
                    page.placingNote = !page.placingNote
                }
                onRemark: page.openPanel("Selected PDF text", pdfSelectionPanel)
                onDiagnostics: page.openPanel("Diagnostics", diagnosticsPanel)
                onChange: {
                    Qt.inputMethod.commit()
                    var editCommand = command
                    var next = value
                    page.withCommittedCell(function() { office.edit(editCommand, [next]) })
                }
                onUndo: {
                    Qt.inputMethod.commit()
                    page.withCommittedCell(function() { office.edit("undo", []) })
                }
                onRedo: {
                    Qt.inputMethod.commit()
                    page.withCommittedCell(function() { office.edit("redo", []) })
                }
            }

            Component {
                id: sourceFind
                SilicaFlickable {
                    id: search
                    implicitHeight: searchFields.height + Theme.paddingMedium
                    contentHeight: implicitHeight
                    clip: true
                    property bool matchCase: false
                    property bool whole: false
                    property int pendingCount: 0
                    property string feedback: ""
                    readonly property bool ready: query.text.length > 0 && !office.busy

                    function resetPreview() {
                        pendingCount = 0
                        feedback = ""
                    }

                    function find(forward) {
                        Qt.inputMethod.hide()
                        resetPreview()
                        if (!sourceEditor.findText(query.text, forward, matchCase, whole))
                            feedback = "No matching text"
                    }

                    function replace(all) {
                        Qt.inputMethod.hide()
                        if (all && !pendingCount) {
                            pendingCount = sourceEditor.countMatches(query.text, matchCase, whole)
                            feedback = pendingCount ? "Replace %1 matches?".arg(pendingCount) : "No matching text"
                            return
                        }
                        var count = sourceEditor.replaceText(query.text, replacement.text, all, matchCase, whole)
                        pendingCount = 0
                        feedback = count ? "%1 replaced".arg(count) : "Select a matching result first"
                    }
                    Column {
                        id: searchFields
                        width: parent.width
                        TextField {
                            id: query
                            width: parent.width
                            label: "Find"
                            placeholderText: label
                            onTextChanged: search.resetPreview()
                            EnterKey.enabled: search.ready
                            EnterKey.onClicked: search.find(true)
                            inputMethodHints: Qt.ImhNoAutoUppercase
                        }
                        TextField {
                            id: replacement
                            width: parent.width
                            visible: page.editing
                            label: "Replace with"
                            placeholderText: label
                            onTextChanged: search.resetPreview()
                            inputMethodHints: Qt.ImhNoAutoUppercase
                        }
                        ToolRow {
                            title: "Match case"
                            selected: search.matchCase
                            detail: selected ? "On" : "Off"
                            onClicked: { search.matchCase = !selected; search.resetPreview() }
                        }
                        ToolRow {
                            title: "Whole words"
                            selected: search.whole
                            detail: selected ? "On" : "Off"
                            onClicked: { search.whole = !selected; search.resetPreview() }
                        }
                        ToolRow { title: "Find next"; enabled: search.ready; onClicked: search.find(true) }
                        ToolRow { title: "Find previous"; enabled: search.ready; onClicked: search.find(false) }
                        ToolRow {
                            title: "Replace selected match"
                            visible: page.editing
                            enabled: search.ready
                            onClicked: search.replace(false)
                        }
                        ToolRow {
                            title: search.pendingCount ? "Confirm replace all" : "Replace all"
                            visible: page.editing
                            enabled: search.ready
                            onClicked: search.replace(true)
                        }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            visible: search.feedback.length > 0
                            text: search.feedback
                            wrapMode: Text.Wrap
                        }
                    }
                    VerticalScrollDecorator {}
                }
            }

            Component {
                id: sourceSyntax
                ChoicePage {
                    title: "Source syntax"
                    choose: function(value) {
                        sourceEditor.flush()
                        office.edit("sourceGrammar", [value])
                    }
                }
            }

            Component {
                id: sourceOutline
                Page {
                    allowedOrientations: Orientation.All
                    SilicaListView {
                        anchors.fill: parent
                        model: page.doc.sourceStructure || []
                        header: PageHeader { title: "Source outline" }
                        delegate: ToolRow {
                            title: Array(modelData.depth + 1).join("    ") + modelData.label
                            detail: modelData.line > 0 ? String(modelData.line) : ""
                            onClicked: if (modelData.line > 0) {
                                pageStack.pop()
                                sourceEditor.goToLine(modelData.line)
                            }
                        }
                        VerticalScrollDecorator {}
                    }
                }
            }

            Component {
                id: slidesPage
                SlideListPage { onSelected: page.movePage(slideIndex) }
            }
            Component {
                id: speakerNotes
                Label {
                    width: parent.width
                    leftPadding: Theme.horizontalPageMargin
                    rightPadding: Theme.horizontalPageMargin
                    wrapMode: Text.Wrap
                    textFormat: Text.PlainText
                    text: ((page.doc.slides || [])[page.pageIndex] || {}).notes || ""
                }
            }

            Component {
                id: pdfSelectionPanel
                Column {
                    ToolRow {
                        title: "Note on selection"
                        onClicked: {
                            page.hidePanel()
                            page.startComposer("noteSelection")
                        }
                    }
                    ToolRow {
                        title: "Highlight selection"
                        onClicked: {
                            page.hidePanel()
                            office.edit("highlight", [])
                        }
                    }
                }
            }

            EditorDrawer {
                id: panelDrawer
                objectName: "editorDrawer"
                anchors.fill: parent
                z: 12
                inset: page.topInset
                title: page.panelTitle
                panel: page.activePanel
                onDismiss: page.hidePanel()
            }
        }
    }
}
