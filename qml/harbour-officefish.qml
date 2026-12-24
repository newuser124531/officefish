import QtQuick 2.6
import Sailfish.Silica 1.0
import Sailfish.Pickers 1.0
import Sailfish.Share 1.0
import OfficeFish 1.0
import "PresentationNavigation.js" as Slides

ApplicationWindow {
    allowedOrientations: Orientation.All
    defaultPageCutoutMode: CutoutMode.AvoidLandscapeCutout
    id: window
    property var recentWordFonts: []
    property var pdfMarkColours: ({highlight:"FFEB3B", underline:"3053A4", strikeout:"A72C35"})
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

    function closeEditor(item, discard) {
        if (editor !== item)
            return
        editor = null
        if (office && office.document.path && !office.busy)
            office.close(!!discard)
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
            onDocumentChosen: window.requestDocument(path, options, options && options.editOnOpen)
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
            readonly property string activeSheetId: sheet && doc.sheets && doc.sheets[doc.activeSheet]
                ? (doc.sheets[doc.activeSheet].id || "") : ""
            readonly property string sheetSelection: sheet ? activeSheetId + ":" + String(doc.sheetRange || []) : ""
            readonly property bool pdf: doc.kind === "pdf"
            readonly property bool fixedReader: !!doc.fixedReader
            readonly property bool slide: doc.kind === "slide"
            readonly property bool rememberPosition: opened && !sheet && !source
            readonly property bool source: doc.kind === "source"
            readonly property bool markdown: source && doc.formatId === "md"
            readonly property bool html: source && doc.formatId === "html"
            readonly property bool modified: !!doc.modified || (source && sourceEditor.pending)
            readonly property string noteDraft: composing && composer.item ? composer.item.draft.trim() : ""
            readonly property bool hasUnsavedChanges: modified || (cellEditing && formulaBar.value !== cellOriginal)
                                                     || noteDraft.length > 0
            property bool codeMode: false
            readonly property bool formatted: (markdown || html) && !codeMode
            property Component activePanel: null
            readonly property bool wordEditing: editing && doc.kind === "word"
            property bool selectingObjects: false
            readonly property bool objectSelected: pdf ? !!doc.pdfObjectSelected : (doc.drawings || []).length > 0
            readonly property bool textSelected: source ? sourceEditor.hasSelection : (doc.selection || []).length > 0 || !!doc.pdfTextSelected
            readonly property bool cellSelected: sheet && !objectSelected && !!doc.cellAddress
            readonly property bool canCopySelection: objectSelected || textSelected || cellSelected
            readonly property bool canDeleteSelection: (source && sourceEditor.hasSelection)
                || objectSelected || cellSelected || (textSelected && (!pdf || !!doc.pdfTyping || !!(doc.pdfField || {}).text))
            readonly property bool canPasteSelection: source ? sourceEditor.canPaste : office.selectionClipboardAvailable
                || (sheet && office.worksheetClipboardAvailable)
                || (office.clipboardTextAvailable && (!pdf || !!doc.pdfTyping || !!(doc.pdfField || {}).text))
            readonly property var pdfFields: (doc.details || {}).pdfFields || []
            readonly property var missingPdfFields: pdfFields.filter(function(field) {
                return field.editable && field.required && field.empty
            })
            property var pdfEditAnchor: null
            property bool startingPdfEditor: false
            readonly property var markColours: window.pdfMarkColours
            property string panelTitle: ""
            readonly property string sessionId: doc.sessionId || documentPath
            readonly property int pageIndex: source ? sourceEditor.sectionIndex
                                              : sheet ? canvas.sectionIndex : canvas.displayedPage
            readonly property int pageCount: source ? sourceEditor.sectionCount
                                              : sheet ? canvas.sectionCount : doc.pageCount || 0
            readonly property real currentZoom: source ? sourceEditor.zoom : canvas.zoom
            backNavigation: !office.busy && !office.operationPending && !hasUnsavedChanges
                            && !cellEditing && !composing && !activePanel && !searchVisible && !selectingObjects
            Component.onDestruction: {
                if (source && sourceEditor && sourceEditor.pending)
                    sourceEditor.flush()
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
            property bool keepCellKeyboard: false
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
            readonly property bool canWatermark: editing && doc.kind === "word"
                                                && (doc.saveFormat === "docx" || doc.saveFormat === "odt")
            readonly property bool guardedBackSwipe: !backNavigation && !office.busy && !activePanel
                                                       && (hasUnsavedChanges || office.operationPending || searchVisible || selectingObjects)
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
            property string pendingSlideAction: ""
            property string pendingLink: ""
            property var linkHistory: []
            property string inkMode: ""
            property string inkColour: "3053A4"
            property real inkWidth: 0.6
            property var focusedPdfField: null
            property string placement: ""
            property var connectorStart: null
            property string connectorPreset: "bentConnector3"
            property string signatureImage: ""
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
            property bool preparingPrint: false
            property bool pendingPrintShare: false
            property var replacingWith: null
            property var pendingOptions: ({})
            property string editOnOpenPath: ""
            property var replacementAfterSave: null
            property bool saveExternalWhenActive: false
            property var storedPosition: null
            property var pendingRestore: null
            property bool restoreInProgress: false
            property bool restoringSheet: false
            property bool presenting: false
            property bool searchVisible: false
            property bool readingSearchPending: false
            property bool findingCellComment: false
            property var sheetKeyboardRange: null
            property bool lockObjectAspect: false
            property var sheetPositions: ({})
            property bool editAfterReflow: false

            function stopComposing() {
                if (composing)
                    Qt.inputMethod.hide()
                editCommand = ""
                applyingEdit = false
                afterNoteApply = null
            }

            function startEditing() {
                if (!controlsEnabled)
                    return
                if (doc.pdfCanEdit) {
                    pdfEditAnchor = canvas.readingPosition()
                    startingPdfEditor = true
                    office.edit("openPdfEditor", [])
                    return
                }
                if (doc.readOnly)
                    return
                if (doc.mobileView) {
                    editAfterReflow = true
                    changeReflow(false)
                    return
                }
                editing = true
                selectionStep = 0
                if (source)
                    setFormatted(false)
                if (pdf)
                    office.edit("pdfFields", [])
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

            function showReadingSearch() {
                hidePanel()
                stopDocumentInput()
                searchVisible = true
                readingSearchFocus.restart()
            }

            function closeReadingSearch() {
                searchVisible = false
                readingSearchPending = false
                Qt.inputMethod.hide()
                if (opened)
                    office.input("endFind", [])
            }

            function present(fromStart) {
                if (!slide || presenting || office.busy)
                    return
                stopDocumentInput()
                var visibleSlides = Slides.visibleSlides(doc.pageCount || 0, doc.slides || [])
                var first = Slides.startPosition(visibleSlides, fromStart ? 0 : pageIndex)
                presenting = true
                if (!pageStack.push(presenterPage, {slides: visibleSlides, position: first}))
                    presenting = false
            }

            function changeReflow(reflow) {
                var anchor = canvas.pointAt(canvas.width / 2, canvas.height / 3, false)
                var pixelsPerMm = Theme.fontSizeSmall / 3.2
                office.edit("setMobileView", [reflow, canvas.width / pixelsPerMm, canvas.height / pixelsPerMm,
                    anchor ? anchor.page : pageIndex, anchor ? anchor.x : 0, anchor ? anchor.y : 0])
            }

            property bool resumeTypingFromPanel: false

            function openPanel(title, panel) {
                if (!activePanel)
                    resumeTypingFromPanel = editing && Qt.inputMethod.visible &&
                        (source ? sourceEditor.typing : editorInput.activeFocus)
                if (source)
                    sourceEditor.pauseTyping()
                else
                    stopDocumentInput()
                panelTitle = title
                activePanel = panel
            }

            function hidePanel(resumeTyping) {
                var restore = resumeTyping && resumeTypingFromPanel
                resumeTypingFromPanel = false
                activePanel = null
                if (pageStack.currentPage && pageStack.currentPage.officeToolSubmenu)
                    pageStack.pop(page)
                if (!restore || status !== PageStatus.Active || !editing)
                    return
                if (source)
                    sourceEditor.resumeTyping()
                else if ((!sheet && !pdf) || doc.pdfTyping || (doc.pdfField || {}).text)
                    focusDocumentInput()
            }

            function commandCatalogue() {
                var document = !sheet && !source && !slide && !pdf
                var rich = document && doc.format !== "txt"
                var workbook = sheet && !doc.delimited
                var editable = editing && !doc.readOnly
                var editReason = doc.readOnly ? "Read-only document" : "Enter editing to use this command"
                var format = doc.formatting || ({})
                var commands = []
                function add(id, name, area, ready, reason, action, keywords) {
                    commands.push({id:id, name:name, area:area, ready:ready, reason:ready ? "" : reason,
                                   run:action, keywords:keywords || ""})
                }
                function panel(id, name, area, ready, reason, component) {
                    add(id, name, area, ready, reason, function() { openPanel(name, component) })
                }
                function edit(id, name, area, ready, reason, args) {
                    add(id, name, area, ready, reason, function() {
                        Qt.inputMethod.commit()
                        withCommittedCell(function() { office.edit(id, args || []) })
                    })
                }
                add("edit", "Edit document", "File", !editing && (!doc.readOnly || doc.pdfCanEdit), editing ? "Already editing" : "Read-only document", startEditing)
                add("save", "Save changes", "File", editing && modified, modified ? editReason : "No pending changes", saveDocument)
                add("pasteText", "Paste text", "Text documents", document && editable && office.clipboardTextAvailable,
                    "Edit a text document with text on the clipboard", pasteDocumentText)
                add("export", qsTranslate("OfficeFish", "Export"), "File", true, "", showExport)
                add("print", "Print", "File", true, "", requestPrint)
                add("share", qsTranslate("OfficeFish", "Share"), "File", true, "", requestShare)
                add("rename", "Rename file", "File", !doc.readOnly || doc.pdfCanEdit, "Read-only document", renameDocument)
                add("details", "Document details", "File", true, "", function() { pageStack.push(detailsPage) })
                add("password", doc.protectedFile ? "Change document password" : "Add document password", "File",
                    editable && !!doc.passwordAvailable, "Edit a writable DOCX, XLSX or PPTX",
                    function() { withCommittedCell(function() { stopDocumentInput(); pageStack.push(passwordEditor) }) })
                add("watermark", "Text watermark", "Text documents", page.canWatermark,
                    "Edit a Word or OpenDocument file", function() { stopDocumentInput(); pageStack.push(watermarkEditor) })
                add("page", "Go to page", "View", pageCount > 0, "No pages available", function() { pageStack.push(pageJump) })
                add("scroll", "Continuous scrolling", "View", !source && !sheet && !continuous, "Already selected or unavailable in this editor",
                    function() { setContinuous(true) })
                add("paged", "Page by page", "View", !source && !sheet && continuous, "Already selected or unavailable in this editor",
                    function() { setContinuous(false) })
                add("width", "Fit to width", "View", true, "", function() { adjustZoom("width") })
                add("zoom", "Reset zoom", "View", true, "", function() { adjustZoom("reset") })
                add("findWord", "Find in document", "Text documents", document, "Open a text document", showReadingSearch)
                add("findPdf", "Find in pages", "View", pdf, "Open a fixed-layout document", showReadingSearch)
                add("present", "Present from this slide", "Presentations", slide, "Open a presentation",
                    function() { page.present(false) })
                add("tools", slide ? "Slide tools" : pdf ? "PDF tools" : sheet ? "Spreadsheet tools" : "Document tools",
                    "Editing", editable, editReason, openEditingTools)
                panel("format", qsTranslate("OfficeFish", "Format"), "Editing", canFormat && editable, editReason, formatPage)
                add("fontSize", "Choose font size", "Formatting", (canFormat || (pdf && !!doc.pdfTyping)) && editable,
                    editReason, chooseQuickSize, "point pt text")
                add("selectObject", "Select objects", "Editing", editable && !source && !doc.delimited && doc.format !== "txt",
                    editReason, toggleObjectSelector, "shape picture drawing signature")
                edit("setBold", "Toggle bold", "Formatting", canFormat && editable, editReason, [!format.Bold])
                edit("setItalic", "Toggle italic", "Formatting", canFormat && editable, editReason, [!format.Italic])
                edit("setUnderline", "Toggle underline", "Formatting", canFormat && editable, editReason, [!format.Underline])
                add("copySelection", "Copy selection", "Clipboard", editable && canCopySelection, "Select text, cells or an object",
                    function() { selectionAction("copy") })
                add("cutSelection", "Cut selection", "Clipboard", editable && canDeleteSelection, "Select editable text, cells or an object",
                    function() { selectionAction("cut") })
                add("pasteSelection", "Paste selection", "Clipboard", editable && canPasteSelection, "Choose an editable destination with a clipboard item",
                    function() { selectionAction("paste") })
                add("deleteSelection", "Delete selection", "Editing", editable && canDeleteSelection, "Select editable text, cells or an object",
                    function() { selectionAction("delete") }, "remove rubbish bin trash")
                add("line", "Draw a line", "Objects", (rich || workbook || slide || pdf) && editable, editReason,
                    function() { beginConnector("line") })
                add("pdfBox", "Insert PDF text box", "PDF", pdf && editable, editReason, function() { pdfAction("text") })
                add("pdfPages", "Organise PDF pages", "PDF", pdf && editable, editReason, function() { pdfAction("pages") })
                add("slideBrowse", "Browse and reorder slides", "Presentations", slide, "Open a presentation", showSlideBrowser)
                add("slideBox", "Insert a slide text box", "Presentations", slide && editable, editReason,
                    function() { editSlide("insertTextBox", []) })
                if (rich) {
                    ["Insert", "Layout", "References", "Review", "Table", "View"].forEach(function(category) {
                        add("wordTools" + category, category + " tools", "Text documents",
                            editable && (category !== "Table" || !!(doc.structure || {}).inTable),
                            category === "Table" ? "Place the cursor inside a table" : editReason,
                            function() { openWordTools(category, category) })
                    })
                }
                edit("undo", "Undo", "Editing", editable && !!doc.canUndo && !source, "No document edit to undo")
                edit("redo", "Redo", "Editing", editable && !!doc.canRedo && !source, "No document edit to redo")
                add("workbookData", "Workbook data", "Spreadsheets", workbook && editable, "Edit a workbook",
                    function() { withCommittedCell(function() {
                        pageStack.push(workbookDataPage, {revealSelection:function() { page.findingCellComment = true }})
                    }) })
                add("function", "Insert spreadsheet function", "Spreadsheets", sheet && editable, "Edit a spreadsheet", insertFunction)
                edit("copyWorksheet", "Copy cell range", "Spreadsheets", sheet && editable, "Edit a spreadsheet")
                edit("selectSheet", "Select all cells", "Spreadsheets", sheet && editable, "Edit a spreadsheet")
                add("paste", "Paste into worksheet", "Spreadsheets", sheet && editable && office.clipboardTextAvailable,
                    "Edit a spreadsheet with text or cells on the clipboard",
                    function() { withCommittedCell(function() { office.pasteWorksheet("all") }) })
                add("review", "Tracked changes by author", "Text documents", rich && editable && !!(doc.structure || {}).hasChanges,
                    "Open a text document with tracked changes in editing mode", function() { pageStack.push(reviewChangesPage) })
                add("comments", "Threaded comments", "Review", (rich || workbook) && editable && !!doc.commentsAvailable,
                    "Edit a document or workbook that supports comments", function() { pageStack.push(commentsPage) })
                add("picture", "Insert picture", "Objects", (rich || workbook || slide) && editable, "Edit a document that supports pictures",
                    function() { pageStack.push(picturePicker) })
                add("photo", "Take a photo", "Objects", (rich || workbook || slide) && editable, "Edit a document that supports pictures", takePicture)
                add("objects", "Shapes and charts", "Objects", (rich || workbook || slide) && editable, "Edit a document that supports objects",
                    function() { pageStack.push(objectCommandPage) })
                add("notes", "PDF notes", "PDF", pdf && !fixedReader, "Open a PDF", function() { pageStack.push(notesPage) })
                add("annotations", "PDF annotations", "PDF", pdf && !fixedReader, "Open a PDF", function() { pageStack.push(pdfAnnotationPage) })
                add("fields", "PDF form fields", "PDF", pdf && !fixedReader, "Open a PDF", function() { pageStack.push(pdfFormPage, {editing:editing}) })
                add("outline", "Document outline", "View", pdf, "Open a fixed-layout document", function() { pageStack.push(pdfOutline) })
                panel("pdfStyle", "Format annotation text", "PDF", pdf && editable && !!doc.pdfTextBox,
                      "Place the cursor inside a PDF text annotation", pdfTextFormatPanel)
                panel("pdfMarkup", "Mark up selected PDF text", "PDF", pdf && editable && !!doc.pdfTextSelected,
                      "Select text in a PDF while editing", pdfSelectionPanel)
                panel("sourceFind", "Find in source", "Source", source, "Open a source file", sourceFind)
                panel("diagnostics", "Source diagnostics", "Source", source, "Open a source file", diagnosticsPanel)
                return commands
            }

            function runCommand(id) {
                var command = commandCatalogue().filter(function(entry) { return entry.id === id })[0]
                if (command && command.ready && !office.busy)
                    command.run()
            }

            function openCommands() {
                hidePanel()
                pageStack.push(commandSearch, {commands:commandCatalogue()})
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
                    page.rememberSheetPosition()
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

            function rememberSheetPosition() {
                if (activeSheetId && !restoreInProgress && !restoreSheetPosition.running)
                    sheetPositions[activeSheetId] = canvas.readingPosition()
            }

            onActiveSheetIdChanged: if (activeSheetId) restoreSheetPosition.restart()
            Timer {
                id: restoreSheetPosition
                interval: 0
                onTriggered: {
                    if (page.restoreInProgress)
                        return
                    var position = page.sheetPositions[page.activeSheetId]
                    if (position)
                        canvas.restoreReadingPosition(position)
                    else
                        canvas.goToStart()
                    page.snapshotPosition()
                }
            }

            function focusDocumentInput() {
                keyboardTimer.restart()
            }

            function toggleObjectSelector() {
                stopDocumentInput()
                inkMode = ""
                placement = ""
                signatureImage = ""
                placingNote = false
                selectionStep = 0
                selectingObjects = !selectingObjects
                if (pdf && !selectingObjects)
                    office.edit("clearPdfObject", [])
            }

            function openToolSubmenu(title, content, category) {
                pageStack.push(toolSubmenu, {heading:title, controls:content, category:category || ""})
            }

            function openWordTools(title, category) {
                if (!activePanel)
                    openEditingTools()
                openToolSubmenu(title, toolsPage, category)
            }

            function selectionAction(action) {
                if (!editing || !controlsEnabled)
                    return
                hidePanel()
                if (source) {
                    sourceEditor.clipboardAction(action)
                    return
                }
                Qt.inputMethod.commit()
                if (action === "paste")
                    office.pasteEditorSelection()
                else
                    office.edit(action + "EditorSelection", [])
            }

            function showSlideBrowser() {
                hidePanel()
                pageStack.push(slidesPage, {currentSlide:pageIndex, organising:editing && !doc.readOnly})
            }

            function openEditingTools() {
                if (source) {
                    openPanel("Tools", sourceTools)
                } else if (pdf) {
                    pdfAction("tools")
                } else if (doc.kind === "word" && doc.format !== "txt") {
                    openPanel("Tools", wordToolsMenu)
                } else if (slide) {
                    openPanel("Tools", slideTools)
                } else {
                    openPanel("Tools", toolsPage)
                }
            }

            function chooseQuickSize() {
                var sizes = [8, 9, 10, 10.5, 11, 12, 13, 14, 15, 16, 18, 20, 22, 24, 26, 28, 32, 36, 42, 48, 60, 72, 96]
                var items = sizes.map(function(size) { return {label:"%1 pt".arg(size), value:size} })
                items.push({label:"Custom size…", value:0})
                Qt.inputMethod.commit()
                pageStack.push(quickSizePage, {title:"Font size", searchable:true, choices:items,
                    currentValue:(doc.formatting || {}).FontSize, choose:function(value) {
                        if (value > 0) {
                            office.edit("setFontSize", [value])
                            return
                        }
                        var dialog = pageStack.push(pdfInkWidth, {title:"Font size", firstLabel:"Points",
                            initialFirst:(page.doc.formatting || {}).FontSize || 12, minimum:1, maximum:400})
                        dialog.applied.connect(function(size) { office.edit("setFontSize", [size]) })
                    }})
            }

            function stopDocumentInput() {
                keyboardTimer.stop()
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
                selectingObjects = false
                endCell()
                inkMode = ""
                placement = ""
                signatureImage = ""
                stopDocumentInput()
                stopComposing()
                Qt.inputMethod.hide()
                selectionStep = 0
                openEditorAfterPoint = false
                placingNote = false
                editing = false
            }

            function back() {
                if (searchVisible) {
                    closeReadingSearch()
                    return
                }
                if (activePanel) {
                    hidePanel()
                    return
                }
                if (office.busy)
                    return
                if (inkMode || placement) {
                    inkMode = ""
                    placement = ""
                    signatureImage = ""
                    return
                }
                if (placingNote) {
                    placingNote = false
                    return
                }
                if (selectingObjects) {
                    toggleObjectSelector()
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
                    office.close(true)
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
                selectingObjects = false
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

            function endCell(keepKeyboard) {
                cellEditing = false
                cellCommitPending = false
                keepCellKeyboard = false
                afterCellCommit = null
                if (!keepKeyboard)
                    formulaBar.endEntry()
                formulaBar.replaceValue(cellText)
            }

            function commitCell(next, keepKeyboard) {
                if (cellCommitPending || office.busy)
                    return
                Qt.inputMethod.commit()
                if (formulaBar.value === cellOriginal) {
                    endCell(keepKeyboard)
                    if (next)
                        next()
                    return
                }
                afterCellCommit = next || null
                keepCellKeyboard = !!keepKeyboard
                cellCommitPending = true
                office.edit("cell", [formulaBar.value, cellColumn, cellRow, cellSheet])
            }

            function commitAndAdvance() {
                var column = cellColumn
                var nextRow = cellRow + 1
                var ownerSheet = cellSheet
                commitCell(function() {
                    // Formula references can be picked on a different sheet.
                    // Read the geometry after the editor returns to the owner.
                    var rows = doc.rowEdges || []
                    var cols = doc.columnEdges || []
                    while (nextRow + 1 < rows.length && rows[nextRow] === rows[nextRow + 1])
                        nextRow++
                    if (doc.activeSheet !== ownerSheet || nextRow >= rows.length - 1 || column < 0 || column >= cols.length - 1) {
                        formulaBar.endEntry()
                        return
                    }
                    canvas.revealCell(cols[column], rows[nextRow], cols[column + 1], rows[nextRow + 1])
                    selectCell(column, nextRow, true)
                }, true)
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
                } else
                    snapshotPosition()
            }

            function chooseReadingMode(value) {
                setContinuous(value)
                if (activePanel === readingModePanel)
                    hidePanel()
            }

            function editSlide(command, args) {
                if (!editing || !slide || office.busy)
                    return
                Qt.inputMethod.commit()
                pendingSlideAction = command
                office.edit("slideAction", [pageIndex, command].concat(args || []))
            }

            function showPdfPoint(item, history) {
                if (!item || item.page < 0 || item.page >= pageCount)
                    return
                if (history) {
                    var anchor = canvas.readingPosition()
                    if (anchor) linkHistory = linkHistory.concat([anchor])
                }
                movePage(item.page)
                canvas.goToPoint(item.page, item.x || 0, item.y || 0)
            }

            function returnFromLink() {
                if (!linkHistory.length)
                    return
                var previous = linkHistory[linkHistory.length - 1]
                linkHistory = linkHistory.slice(0, -1)
                movePage(previous.page)
                canvas.restoreReadingPosition(previous)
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
                        if (page.sheet)
                            page.findingCellComment = true
                        else if (item.page >= 0)
                            page.movePage(item.page)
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
                sheetKeyboardRange = null
                if (!enter)
                    canvas.forceActiveFocus()
                office.edit("selectCells", [column, row, column, row])
            }

            function moveSheetByKey(event) {
                if (!sheet || !editing || cellEditing || activePanel || office.busy)
                    return false
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_C) {
                    office.edit("copyWorksheet", [])
                    return true
                }
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_V) {
                    office.pasteWorksheet("all")
                    return true
                }
                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_A) {
                    canvas.sheetRange = true
                    office.edit("selectSheet", [])
                    return true
                }
                if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier))
                    return false
                var dc = event.key === Qt.Key_Left ? -1 : event.key === Qt.Key_Right ? 1 : 0
                var dr = event.key === Qt.Key_Up ? -1 : event.key === Qt.Key_Down ? 1 : 0
                if (!dc && !dr)
                    return false
                var extend = !!(event.modifiers & Qt.ShiftModifier)
                var anchor = extend && sheetKeyboardRange ? sheetKeyboardRange : {
                    column:doc.column, row:doc.row, endColumn:doc.column, endRow:doc.row
                }
                var range = doc.sheetRange || []
                var col = anchor.endColumn
                var row = anchor.endRow
                if (!extend && range.length === 4) {
                    if (dc) col = range[dc > 0 ? 2 : 0]
                    if (dr) row = range[dr > 0 ? 3 : 1]
                }
                var columns = doc.columnEdges || []
                var rows = doc.rowEdges || []
                function step(index, direction, edges) {
                    if (!direction)
                        return index
                    var next = index + direction
                    while (next >= 0 && next + 1 < edges.length && edges[next + 1] === edges[next])
                        next += direction
                    return next >= 0 && next + 1 < edges.length ? next : index
                }
                col = step(col, dc, columns)
                row = step(row, dr, rows)
                if (col < 0 || row < 0)
                    return true
                anchor.endColumn = col
                anchor.endRow = row
                sheetKeyboardRange = extend ? anchor : null
                canvas.sheetRange = extend
                office.edit("selectCells", [extend ? anchor.column : col, extend ? anchor.row : row, col, row])
                canvas.goToPoint(0, columns[col], rows[row])
                return true
            }

            function sheetObjectAt(x, y) {
                return (doc.sheetObjects || []).some(function(points) {
                    if (points.length !== 8)
                        return false
                    var firstSide = 0
                    for (var edge = 0; edge < 8; edge += 2) {
                        var next = (edge + 2) % 8
                        var side = (points[next] - points[edge]) * (y - points[edge + 1])
                            - (points[next + 1] - points[edge + 1]) * (x - points[edge])
                        if (side && side * firstSide < 0)
                            return false
                        if (side)
                            firstSide = side
                    }
                    return firstSide !== 0
                })
            }

            function beginConnector(preset) {
                connectorPreset = pdf || preset === "line" ? "line" : "bentConnector3"
                hidePanel()
                stopDocumentInput()
                connectorStart = null
                placement = "connector"
                message = connectorPreset === "line" ? "Tap the first end of the line" : "Tap the first end of the connector"
            }

            function placeConnector(index, x, y) {
                if (!connectorStart || connectorStart.page !== index || connectorStart.sheet !== activeSheetId) {
                    connectorStart = {page:index, sheet:activeSheetId, x:x, y:y}
                    message = "Tap the other end on the same page or sheet"
                    return
                }
                var first = connectorStart
                connectorStart = null
                placement = ""
                selectingObjects = true
                office.edit("drawConnector", [index, first.x, first.y, x, y, connectorPreset])
            }

            function tapDocument(index, x, y, repeats) {
                if (composing)
                    return
                if (!editing) {
                    if (pdf) {
                        if (repeats === 2)
                            office.input("pdfSelectView", [index, x, y, index, x, y, true])
                        else
                            office.input("pdfLinkAt", [index, x, y])
                    }
                    else if (doc.kind === "word" && repeats === 1)
                        office.input("wordLinkAt", [index, x, y])
                    else if (!sheet && (repeats === 2 || (doc.selection || []).length))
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
                if (placement === "connector") {
                    placeConnector(index, x, y)
                } else if (placement === "pdfText") {
                    placement = ""
                    openEditorAfterPoint = true
                    office.edit("pdfFreeText", [index, x, y])
                } else if (placement === "signature") {
                    placement = ""
                    selectingObjects = true
                    office.edit("placeSignature", [index, x, y, signatureImage])
                    signatureImage = ""
                } else if (placingNote) {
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
                } else if (selectingObjects && pdf) {
                    focusedPdfField = null
                    office.edit("pdfSelectObject", [index, x, y])
                } else if (selectingObjects && !sheet) {
                    office.edit("selectOfficeFishObject", [index, x, y])
                } else if (sheet) {
                    if (sheetObjectAt(x, y))
                        office.edit("selectSheetObject", [0, x, y, x, y])
                    else
                        selectCell(column, row, !selectingObjects && (repeats === 2 || (column === doc.column && row === doc.row)))
                } else if (pdf || slide) {
                    if (pdf)
                        focusedPdfField = null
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
                } else if (pdf && !editing) {
                    office.input("pdfSelectView", [index, x, y, index, x, y, true])
                } else {
                    Qt.inputMethod.commit()
                    office.input("point", [x, y, 2, index])
                }
            }

            function selectDocumentRange(start, end) {
                if (!sheet) {
                    if (pdf && !editing)
                        office.input("pdfSelectView", [start.page, start.x, start.y, end.page, end.x, end.y, false])
                    else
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
                    office.close(true)
                } else {
                    editOnOpenPath = request.options.editOnOpen ? request.path : ""
                    var options = {}
                    Object.keys(request.options).forEach(function(key) {
                        if (key !== "editOnOpen")
                            options[key] = request.options[key]
                    })
                    pendingOptions = options
                    office.open(request.path, options, "")
                }
            }

            function scheduleExternalOpen() {
                externalOpenTimer.restart()
            }

            function processExternalFiles() {
                if (office.busy || preparingPrint || pendingPrintShare || status !== PageStatus.Active)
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
                if (!opened || restoreInProgress || doc.mobileView || (!source && !canvas.sizes.length))
                    return
                if (source) {
                    storedPosition = sourceEditor.readingPosition()
                } else {
                    storedPosition = canvas.readingPosition()
                    if (storedPosition && sheet) {
                        storedPosition.kind = "sheet"
                        storedPosition.sheetName = doc.sheetName
                        storedPosition.range = doc.sheetRange || []
                    }
                }
                positionTimer.restart()
            }

            function persistPosition() {
                if (storedPosition)
                    office.saveReadingPosition(storedPosition.path, storedPosition)
                storedPosition = null
            }

            function showExport() {
                hidePanel()
                stopDocumentInput()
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

            function pasteDocumentText() {
                if (!editing || !controlsEnabled || !editorInput.enabled || !office.clipboardTextAvailable)
                    return
                hidePanel()
                Qt.inputMethod.commit()
                office.pasteDocumentText()
            }

            function requestPrint() {
                if (!opened || office.busy || composing || preparingPrint || pendingPrintShare)
                    return
                withCommittedCell(function() {
                    hidePanel()
                    if (editorInput.activeFocus) {
                        stopDocumentInput()
                    } else {
                        Qt.inputMethod.commit()
                        Qt.inputMethod.hide()
                    }
                    preparingPrint = source ? office.printDocument(sourceEditor.draft) : office.printDocument()
                })
            }

            Keys.onEscapePressed: if (opened || activePanel) {
                back()
                event.accepted = true
            }
            Keys.onPressed: if (page.moveSheetByKey(event)) event.accepted = true

            onSessionIdChanged: {
                persistPosition()
                sheetPositions = ({})
                pendingRestore = null
                selectingObjects = false
                editAfterReflow = false
                restoringSheet = false
                restoreInProgress = !!doc.path && doc.path !== editOnOpenPath
                hidePanel()
                codeMode = html
                searchVisible = false
                readingSearchPending = false
                if (sourceEditor)
                    sourceEditor.wrapLines = true
                stopComposing()
                stopDocumentInput()
                endCell()
                inkMode = ""
                placement = ""
                linkHistory = []
                pendingLink = ""
                focusedPdfField = null
                pagedIndex = 0
                continuous = doc.kind !== "slide"
                editing = false
                selectionStep = 0
                openEditorAfterPoint = false
                placingNote = false
                shareAfterSave = false
                shareWhenActive = false
                sharePath = ""
                printPath = ""
                pendingPrintShare = false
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
                    if (page.source && position && position.kind === "source") {
                        page.codeMode = !position.formatted
                        page.continuous = position.continuous !== false
                        sourceEditor.restoreReadingPosition(position)
                    } else if (page.sheet && position && position.kind === "sheet") {
                        var sheets = page.doc.sheets || []
                        for (var index = 0; index < sheets.length; ++index) {
                            if (!sheets[index].hidden && sheets[index].name === position.sheetName) {
                                if (office.busy) {
                                    restart()
                                    return
                                }
                                page.restoringSheet = true
                                office.edit("restoreSheet", [index, position.range || []])
                                return
                            }
                        }
                    } else if (canvas.sizes.length && position && !position.kind && position.page !== undefined) {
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
            onSheetSelectionChanged: if (sheet && !restoreInProgress) sheetSnapshot.restart()
            Timer { id: sheetSnapshot; interval: 35; onTriggered: page.snapshotPosition() }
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
                    window.closeEditor(page, true)
                if (status !== PageStatus.Active)
                    return
                presenting = false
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

            Timer {
                id: linkPrompt
                interval: 0
                onTriggered: if (!office.busy && page.status === PageStatus.Active && page.pendingLink) {
                    var target = page.pendingLink
                    page.pendingLink = ""
                    pageStack.push(confirmExternalLink, {address: target})
                }
            }

            Connections {
                target: office

                onBusyChanged: {
                    if (office.busy)
                        page.message = ""
                    else {
                        exitTimer.restart()
                        externalOpenTimer.restart()
                        if (page.pendingLink) linkPrompt.restart()
                    }
                }

                onExternalLink: {
                    page.pendingLink = url
                    linkPrompt.restart()
                }

                onViewNavigation: page.showPdfPoint({page: index, x: x, y: y}, link)

                onNotice: {
                    page.message = message
                    page.errorMessage = error
                    if (!error)
                        clearNotice.restart()
                }

                onOperationCompleted: {
                    if (page.startingPdfEditor) {
                        page.startingPdfEditor = false
                        var anchor = page.pdfEditAnchor
                        page.pdfEditAnchor = null
                        if (!error) {
                            page.editing = true
                            if (anchor)
                                canvas.restoreReadingPosition(anchor)
                        }
                    }
                    if (page.readingSearchPending) {
                        page.readingSearchPending = false
                        var match = (page.doc.selection || [])[0]
                        if (!error && page.searchVisible && match && match.points && match.points.length >= 2)
                            page.showPdfPoint({page:match.page, x:match.points[0], y:match.points[1]}, false)
                    }
                    if (page.editOnOpenPath) {
                        var editPath = page.editOnOpenPath
                        page.editOnOpenPath = ""
                        if (!error && page.documentPath === editPath) {
                            page.startEditing()
                            if (page.doc.kind === "word" && page.editing && !editorInput.activeFocus
                                    && page.status === PageStatus.Active)
                                page.focusDocumentInput()
                        }
                    } else if (page.findingCellComment) {
                        page.findingCellComment = false
                        restoreSheetPosition.stop()
                        var cell = page.doc.selectedCell
                        if (!error && cell) {
                            canvas.sheetRange = true
                            canvas.goToPoint(0, cell.x, cell.y)
                        }
                    } else if (page.restoringSheet) {
                        page.restoringSheet = false
                        var restored = page.pendingRestore
                        page.pendingRestore = null
                        if (!error && restored) {
                            page.continuous = restored.continuous !== false
                            canvas.sheetRange = restored.range && restored.range.length === 4
                                && (restored.range[0] !== restored.range[2] || restored.range[1] !== restored.range[3])
                            restoreSheetPosition.stop()
                            canvas.restoreReadingPosition(restored)
                        }
                        page.restoreInProgress = false
                    } else if (page.editAfterReflow) {
                        page.editAfterReflow = false
                        if (!error)
                            page.startEditing()
                    } else if (page.pendingSlideAction) {
                        var action = page.pendingSlideAction
                        page.pendingSlideAction = ""
                        if (!error) {
                            if (page.doc.page >= 0 && page.doc.page < page.pageCount && page.doc.page !== page.pageIndex)
                                page.movePage(page.doc.page)
                            if (action === "insertTextBox") {
                                page.hidePanel()
                                page.focusDocumentInput()
                            }
                        }
                    } else if (page.checkingExit) {
                        var destination = page.checkingExit
                        page.checkingExit = ""
                        if (!error)
                            page.showExitChoices(destination)
                    } else if (page.cellCommitPending) {
                        page.cellCommitPending = false
                        if (!error) {
                            var continuation = page.afterCellCommit
                            page.endCell(page.keepCellKeyboard)
                            if (continuation)
                                continuation()
                        } else {
                            formulaBar.focusEditor()
                        }
                    } else if (page.startCellAfterSelection) {
                        page.startCellAfterSelection = false
                        if (!error)
                            page.startCell()
                        else
                            formulaBar.endEntry()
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
                            if (page.doc.pdfTyping || (page.doc.pdfField || {}).text || (page.slide && page.doc.cursor))
                                page.focusDocumentInput()
                            else if (page.doc.pdfChoice && page.doc.pdfChoice.id)
                                pageStack.push(pdfFieldChoices, {field: page.doc.pdfChoice})
                            else if (selectedNote)
                                page.openNote(page.doc.pdfNoteId)
                        }
                    }
                    if (error) {
                        if (page.preparingPrint) {
                            page.preparingPrint = false
                            externalOpenTimer.restart()
                        }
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
                    page.pendingPrintShare = true
                    page.preparingPrint = false
                }
            }

            Timer {
                id: keyboardTimer
                interval: 0
                onTriggered: if (page.status === PageStatus.Active && editorInput.enabled && !page.activePanel
                                 && !page.selectingObjects && !page.inkMode && !page.placement) {
                    editorInput.forceActiveFocus()
                    Qt.inputMethod.show()
                }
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

            Timer {
                interval: 0
                running: page.pendingPrintShare && !office.busy && page.status === PageStatus.Active
                onTriggered: {
                    if (page.printPath)
                        printAction.trigger()
                    page.pendingPrintShare = false
                    externalOpenTimer.restart()
                }
            }

            function takePicture() {
                var path = office.prepareCameraPhoto()
                if (path)
                    pageStack.push(cameraCapture, {destination: path, targetPage: (page.slide || page.pdf) ? page.pageIndex : -1})
            }

            Component { id: cameraCapture; CameraCapture {} }
            Component { id: formatPage; FormatPage {} }
            Component { id: quickSizePage; ChoicePage {} }
            Component {
                id: wordToolsMenu
                SilicaFlickable {
                    implicitHeight: wordToolsRows.height + Theme.paddingLarge
                    contentHeight: implicitHeight
                    clip: true
                    Column {
                        id: wordToolsRows
                        width: parent.width
                        Repeater {
                            model: {
                                var entries = ["Insert", "Layout", "References", "Review", "View"]
                                var structure = page.doc.structure || {}
                                if (structure.inTable) entries.unshift("Table")
                                if (structure.inHeaderFooter) entries.unshift("Header")
                                if ((page.doc.drawings || []).length) entries.unshift("Picture")
                                return entries
                            }
                            delegate: ToolRow {
                                title: modelData === "Header" ? "Header and footer" : modelData
                                onClicked: page.openWordTools(title, modelData)
                            }
                        }
                        Loader { width: parent.width; sourceComponent: clipboardTools }
                    }
                    VerticalScrollDecorator {}
                }
            }
            Component { id: objectCommandPage; ObjectTools { slideIndex: page.slide ? page.pageIndex : -1; drawConnector: page.beginConnector } }
            Component {
                id: toolSubmenu
                Page {
                    id: sub
                    property bool officeToolSubmenu: true
                    property string heading
                    property string category
                    property Component controls
                    allowedOrientations: Orientation.All

                    PageHeader {
                        id: submenuHeader
                        anchors.top: parent.top
                        anchors.topMargin: page.topInset
                        title: sub.heading
                    }
                    Loader {
                        anchors.top: submenuHeader.bottom
                        anchors.bottom: parent.bottom
                        width: parent.width
                        sourceComponent: sub.controls
                        onLoaded: if (sub.category)
                            item.ribbonTab = sub.category
                    }
                }
            }
            Component { id: commandSearch; CommandSearch {} }
            Component {
                id: clipboardTools
                SelectionCommands {
                    canCopy: page.canCopySelection
                    canDelete: page.canDeleteSelection
                    canPaste: page.canPasteSelection
                    onClipboardAction: page.selectionAction(action)
                    onSearchCommands: page.openCommands()
                }
            }
            Component {
                id: sourceTools
                Column {
                    Loader { width: parent.width; sourceComponent: clipboardTools }
                    ToolRow { title: "Diagnostics"; onClicked: page.openToolSubmenu(title, diagnosticsPanel) }
                }
            }
            Component { id: workbookDataPage; WorkbookDataPage {} }
            Component {
                id: picturePicker
                FilePickerPage {
                    title: "Choose a picture"
                    onSelectedContentPropertiesChanged: {
                        var path = selectedContentProperties ? selectedContentProperties.filePath : ""
                        if (path)
                            office.edit("insertPicture", [path, (page.slide || page.pdf) ? page.pageIndex : -1])
                    }
                }
            }
            Component {
                id: toolsPage
                ToolsPage {
                    pageIndex: page.pageIndex
                    revealWorkbookSelection: function() { page.findingCellComment = true }
                    selectionMenu: page.sheet || page.doc.format === "txt" ? clipboardTools : null
                    drawOnDocument: function(signature) {
                        page.hidePanel()
                        pageStack.push(drawSignature, {signature:signature})
                    }
                    findDocument: page.showReadingSearch
                    changeReflow: function() {
                        page.hidePanel()
                        page.changeReflow(!page.doc.mobileView)
                    }
                    openWatermark: page.canWatermark ? function() {
                        pageStack.push(watermarkEditor)
                    } : null
                    exportDocument: page.showExport
                    pickPicture: function() { pageStack.push(picturePicker) }
                    takePicture: page.takePicture
                    drawConnector: page.beginConnector
                    reviewChanges: function() { pageStack.push(reviewChangesPage) }
                    chooseFunction: page.insertFunction
                    chooseSelection: function() { page.selectionStep = 1 }
                    onDismiss: page.hidePanel()
                }
            }
            Component { id: notesPage; PdfNotesPage { openNote: page.openNote } }
            Component { id: commentsPage; PdfNotesPage { comments: true; openNote: page.openComment } }
            Component { id: notePage; PdfNotePage {} }
            Component { id: reviewChangesPage; ReviewChangesPage {} }
            Component {
                id: pdfAnnotationPage
                PdfAnnotationsPage {
                    editing: page.editing
                    onJump: {
                        pageStack.pop()
                        if (page.editing)
                            office.edit("pdfAnnotationAction", [annotation.id, "select"])
                        else
                            page.showPdfPoint(annotation, true)
                    }
                }
            }
            Component { id: pdfTextFormatPanel; PdfTextFormat {} }
            Component { id: watermarkEditor; WordWatermarkPage {} }
            Component { id: passwordEditor; DocumentPasswordDialog {} }
            Component { id: detailsPage; DocumentDetailsPage {} }
            Timer {
                id: readingSearchFocus
                interval: 80
                onTriggered: if (readingSearch.item) readingSearch.item.focusQuery()
            }
            Component {
                id: confirmExternalLink
                Dialog {
                    property string address
                    onAccepted: Qt.openUrlExternally(address)
                    Column {
                        width: parent.width
                        DialogHeader { title: "Open external link?"; acceptText: "Open link" }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            text: address
                            textFormat: Text.PlainText
                            wrapMode: Text.WrapAnywhere
                        }
                    }
                }
            }
            Component {
                id: pdfFieldChoices
                ChoicePage {
                    property var field
                    title: "Form choices"
                    currentValue: field && field.selected.length ? field.selected[0] : undefined
                    choices: field ? field.options.map(function(label, index) { return {label: label, value: index} }) : []
                    choose: function(value) { office.edit("pdfFieldOption", [field.id, value]) }
                }
            }
            Component {
                id: functionsPanel
                Item {
                    id: functionPicker
                    implicitHeight: Math.min(Theme.itemSizeSmall * 7, page.height * 0.7)
                    readonly property var catalogue: (page.doc.details || {}).formulaCatalogue || []
                    property string category: ""
                    readonly property var groups: catalogue.reduce(function(names, item) {
                        if (names.indexOf(item.group) < 0)
                            names.push(item.group)
                        return names
                    }, []).sort()
                    TextField {
                        id: findFunction
                        width: parent.width
                        placeholderText: "Find a function"
                        label: "Find a function"
                        softwareInputPanelEnabled: true
                    }
                    ComboBox {
                        id: groupFilter
                        anchors.top: findFunction.bottom
                        width: parent.width
                        label: "Category"
                        menu: ContextMenu {
                            MenuItem { text: "All"; onClicked: functionPicker.category = "" }
                            Repeater {
                                model: functionPicker.groups
                                MenuItem { text: modelData; onClicked: functionPicker.category = modelData }
                            }
                        }
                    }
                    SilicaListView {
                        width: parent.width
                        anchors.top: groupFilter.bottom
                        anchors.bottom: parent.bottom
                        clip: true
                        model: {
                            var query = findFunction.text.trim().toUpperCase()
                            var common = ["SUM", "AVERAGE", "COUNT", "MIN", "MAX", "IF", "ROUND", "TODAY"]
                            return functionPicker.catalogue.filter(function(item) {
                                return item.name.indexOf(query) >= 0
                                    && (!functionPicker.category || functionPicker.category === item.group)
                            }).sort(function(a, b) {
                                var rank = function(item) {
                                    if (query)
                                        return item.name.indexOf(query) === 0 ? 0 : 1
                                    var index = common.indexOf(item.name)
                                    return index < 0 ? common.length : index
                                }
                                return rank(a) - rank(b) || a.name.localeCompare(b.name)
                            })
                        }
                        delegate: ToolRow {
                            readonly property string functionName: modelData.name
                            title: functionName
                            detail: modelData.signature || (modelData.min !== undefined
                                ? modelData.min === modelData.max ? "%1 arguments".arg(modelData.min) : "%1–%2 arguments".arg(modelData.min).arg(modelData.max)
                                : modelData.group)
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
                    property string folder: page.doc.readOnly ? office.defaultFolder() : office.containingFolder(page.documentPath)
                    readonly property string filename: basename.text.trim()
                    allowedOrientations: Orientation.All
                    canAccept: filename.length > 0 && filename.indexOf("/") === -1
                               && filename.indexOf("\n") === -1 && filename.indexOf("\r") === -1
                               && (!page.doc.saveFormat || filename.toLowerCase().slice(-page.doc.saveFormat.length - 1)
                                  === "." + page.doc.saveFormat)

                    onAccepted: {
                        page.shareAfterSave = forSharing
                        page.exitAfterSave = exitTarget
                        office.saveCopy(folder, filename, page.source ? sourceEditor.draft : undefined)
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
                    Component {
                        id: copyFolders
                        FolderPage { onSelected: copyPage.folder = path }
                    }

                    SilicaFlickable {
                        anchors.fill: parent
                        contentHeight: copyBody.height
                        Column {
                            id: copyBody
                            width: parent.width
                            DialogHeader {
                                title: copyPage.forSharing ? "Share a copy" : "Save a copy"
                                acceptText: qsTranslate("OfficeFish", "Save")
                            }
                            TextField {
                                id: basename
                                width: parent.width
                                label: "Filename"
                                text: page.doc.suggestedCopyName || ""
                                softwareInputPanelEnabled: true
                                inputMethodHints: Qt.ImhNoAutoUppercase | Qt.ImhNoPredictiveText
                            }
                            ToolRow { title: "Folder"; detail: copyPage.folder; onClicked: pageStack.push(copyFolders, {folder:copyPage.folder}) }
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
                        DialogHeader { title: "Save and share"; acceptText: qsTranslate("OfficeFish", "Save") }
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
                        title: page.doc.copyRequired ? "Save a copy" : qsTranslate("OfficeFish", "Save")
                        onClicked: page.resolveExit("save")
                    }
                    ToolRow { objectName: "discardAndLeave"; title: "Discard"; onClicked: page.resolveExit("discard") }
                    ToolRow { objectName: "cancelLeave"; title: qsTranslate("OfficeFish", "Cancel"); onClicked: page.resolveExit("cancel") }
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
                        ToolRow { title: qsTranslate("OfficeFish", "Cancel"); onClicked: pageStack.pop() }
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
                    searchable: true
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
                id: sourceLineJump
                Dialog {
                    canAccept: /^[0-9]+$/.test(line.text) && Number(line.text) >= 1 && Number(line.text) <= sourceEditor.lineCount
                    onAccepted: sourceEditor.goToLine(Number(line.text))
                    Column {
                        width: parent.width
                        DialogHeader { title: "Go to source line"; acceptText: "Go" }
                        TextField {
                            id: line
                            label: "Line number (1–%1)".arg(sourceEditor.lineCount)
                            width: parent.width
                            inputMethodHints: Qt.ImhDigitsOnly
                            softwareInputPanelEnabled: true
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
                                  : page.doc.recovered ? "Recovered draft"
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
                            text: qsTranslate("OfficeFish", "Done")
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
                Loader {
                    id: readingSearch
                    width: parent.width
                    active: page.searchVisible
                    sourceComponent: ReadingSearch {
                        replaceAllowed: page.editing && page.doc.kind === "word"
                        result: page.doc.search || ({})
                        onDismiss: page.closeReadingSearch()
                        onFind: {
                            page.readingSearchPending = true
                            if (page.pdf)
                                office.edit("pdfFind", [page.pageIndex, query, matchCase, whole, forward])
                            else
                                office.edit("find", [query, matchCase, whole, forward])
                        }
                        onReplace: {
                            page.readingSearchPending = true
                            office.edit("replace", [query, value, matchCase, whole, all])
                        }
                    }
                }

                Row {
                    width: parent.width
                    visible: page.markdown || page.html
                    height: visible ? Theme.itemSizeExtraSmall : 0
                    CompactButton {
                        width: parent.width / 2
                        text: "Code"
                        primary: !page.formatted
                        onClicked: page.setFormatted(false)
                    }
                    CompactButton {
                        width: parent.width / 2
                        text: page.html ? "Static preview" : "Formatted"
                        primary: page.formatted
                        onClicked: page.setFormatted(true)
                    }
                }

                FormulaBar {
                    id: formulaBar
                    width: parent.width
                    visible: page.opened && page.sheet
                    height: visible ? implicitHeight : 0
                    editable: page.editing
                    availableFunctions: (page.doc.details || {}).functions || []
                    address: page.cellEditing ? page.cellOwner : page.doc.cellAddress || ""
                    entering: page.cellEditing
                    working: office.busy
                    onBegin: page.startCell()
                    onAccept: page.commitCell()
                    onAdvance: page.commitAndAdvance()
                    onClear: page.withCommittedCell(function() { office.edit("clearCells", []) })
                    onCancel: page.endCell()
                    onFunctions: page.insertFunction()
                    onFormulaChanged: if (formula && !availableFunctions.length) office.input("functions", [])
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
                            ToolRow { title: "Find a command"; onClicked: invoke(page.openCommands) }
                            ToolRow { title: "Document details"; onClicked: invoke(function() { pageStack.push(detailsPage) }) }
                            ToolRow {
                                title: page.doc.copyRequired ? "Save changes to a copy" : "Save changes"
                                visible: page.editing
                                enabled: !office.busy && !!page.doc.modified
                                onClicked: invoke(page.saveDocument)
                            }
                            ToolRow {
                                title: "Save a copy"
                                visible: !!page.doc.saveFormat || page.source
                                onClicked: pageStack.push(copyDialog)
                            }
                            ToolRow {
                                title: qsTranslate("OfficeFish", "Share")
                                onClicked: invoke(page.requestShare)
                            }
                            ToolRow {
                                title: page.doc.protectedFile ? "Change document password" : "Add document password"
                                visible: page.editing && !!page.doc.passwordAvailable
                                onClicked: invoke(function() { page.runCommand("password") })
                            }
                            ToolRow {
                                title: qsTranslate("OfficeFish", "Export")
                                onClicked: invoke(page.showExport)
                            }
                            ToolRow {
                                title: qsTranslate("OfficeFish", "Open as text")
                                visible: page.doc.delimited
                                onClicked: invoke(function() { pageStack.push(openText, {path: page.documentPath}) })
                            }
                            ToolRow {
                                title: "Print"
                                onClicked: invoke(page.requestPrint)
                            }
                            ToolRow {
                                title: "Paste text"
                                visible: page.doc.kind === "word" && page.editing
                                enabled: office.clipboardTextAvailable && !office.busy
                                onClicked: invoke(page.pasteDocumentText)
                            }
                            SectionTitle { text: "View" }
                            ToolRow {
                                title: "Present from this slide"
                                visible: page.slide
                                onClicked: invoke(function() { page.present(false) })
                            }
                            ToolRow {
                                title: "Present from start"
                                visible: page.slide
                                onClicked: invoke(function() { page.present(true) })
                            }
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
                                title: page.doc.mobileView ? "Return to page layout" : "Reflow text for the screen"
                                visible: page.doc.kind === "word" && !page.editing
                                onClicked: invoke(function() { page.changeReflow(!page.doc.mobileView) })
                            }
                            ToolRow {
                                title: page.editing ? "Find and replace" : "Find text"
                                visible: page.doc.kind === "word"
                                onClicked: invoke(page.showReadingSearch)
                            }
                            ToolRow {
                                title: "Open link at cursor"
                                visible: page.doc.kind === "word" && !!page.doc.link
                                onClicked: invoke(function() { office.edit("followLink", []) })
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
                                title: "Show whitespace"
                                detail: sourceEditor.whitespace ? "On" : "Off"
                                visible: page.source
                                onClicked: sourceEditor.whitespace = !sourceEditor.whitespace
                            }
                            ToolRow {
                                title: "Indentation guides"
                                detail: sourceEditor.indentGuides ? "On" : "Off"
                                visible: page.source
                                onClicked: sourceEditor.indentGuides = !sourceEditor.indentGuides
                            }
                            ToolRow {
                                title: "Go to source line"
                                visible: page.source
                                onClicked: invoke(function() { page.setFormatted(false); pageStack.push(sourceLineJump) })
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
                                title: "Text watermark"
                                visible: page.canWatermark
                                onClicked: invoke(function() { page.runCommand("watermark") })
                            }
                            ToolRow {
                                title: "Restore picture size"
                                visible: page.editing && page.doc.kind === "word" && page.doc.formatId !== "pdf"
                                         && !!(page.doc.drawings || []).length
                                onClicked: invoke(function() { office.edit("restorePictureSize", []) })
                            }
                            ToolRow {
                                title: "Keep object proportions when resizing"
                                visible: page.editing && ((page.doc.drawings || [])[0] || {}).canResize === true
                                selected: page.lockObjectAspect
                                detail: selected ? "On" : "Off"
                                onClicked: page.lockObjectAspect = !selected
                            }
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
                                visible: page.pdf && !page.fixedReader
                                onClicked: page.runCommand("notes")
                            }
                            ToolRow {
                                title: page.fixedReader ? "Find text" : "Find in PDF"
                                visible: page.pdf
                                onClicked: invoke(page.showReadingSearch)
                            }
                            ToolRow {
                                title: "Document outline"
                                visible: page.pdf
                                onClicked: invoke(function() { pageStack.push(pdfOutline) })
                            }
                            ToolRow {
                                title: "Page thumbnails"
                                visible: page.pdf
                                onClicked: invoke(function() { pageStack.push(slidesPage, {currentSlide: page.pageIndex, pdf: true}) })
                            }
                            ToolRow {
                                title: "Return to previous link position"
                                visible: page.pdf && page.linkHistory.length > 0
                                onClicked: invoke(page.returnFromLink)
                            }
                            ToolRow {
                                title: "PDF form fields"
                                visible: page.pdf && !page.fixedReader
                                onClicked: invoke(function() { pageStack.push(pdfFormPage, {editing: page.editing}) })
                            }
                            ToolRow {
                                title: "Comments"
                                visible: !!page.doc.commentsAvailable
                                onClicked: invoke(function() { pageStack.push(commentsPage) })
                            }
                            ToolRow {
                                title: "Add comment"
                                visible: page.editing && !!page.doc.commentsAvailable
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
                presenting: page.presenting
                document: page.doc
                sheet: page.sheet
                slide: page.slide
                formulaSelecting: formulaBar.formula
                editing: page.editing
                continuous: page.continuous
                pagedIndex: page.pagedIndex
                canPoint: page.editing && !office.busy && !page.composing && !office.operationPending
                canSelect: page.opened && !office.busy && !page.composing && !page.cellEditing
                           && !page.placingNote && !page.placement && !page.inkMode && !page.selectingObjects
                           && (!page.slide || page.editing) && (!page.sheet || page.editing)
                allowBackSwipe: page.guardedBackSwipe
                onTapped: page.tapDocument(pageNumber, xMm, yMm, 1)
                onDoubleTapped: if (!page.cellEditing) page.tapDocument(pageNumber, xMm, yMm, 2)
                onReadingDoubleTap: canvas.setZoom(canvas.zoom > 1.01 ? 1 : 2.5, x, y)
                onHeld: page.selectWordAt(pageNumber, xMm, yMm)
                onRangeSelected: page.selectDocumentRange(start, end)
                onFormulaReference: page.formulaRange(start, end)
                onSelectAxis: page.withCommittedCell(function() {
                    canvas.sheetRange = true
                    page.sheetKeyboardRange = null
                    canvas.forceActiveFocus()
                    office.edit(column ? "selectColumns" : "selectRows", [index, index])
                })
                onResizeAxis: if (!page.doc.delimited) page.withCommittedCell(function() {
                    office.edit("resizeAxis", [column, index, millimetres])
                })
                onSelectSheet: page.withCommittedCell(function() {
                    canvas.sheetRange = true
                    canvas.forceActiveFocus()
                    office.edit("selectSheet", [])
                })
                onFillDragged: if (!page.doc.delimited) page.withCommittedCell(function() {
                    var col = page.cellIndex(page.doc.columnEdges, end.x)
                    var row = page.cellIndex(page.doc.rowEdges, end.y)
                    if (col >= 0 && row >= 0)
                        office.edit("fillByDrag", [col, row])
                })
                onReadingChanged: {
                    page.snapshotPosition()
                    page.rememberSheetPosition()
                }
                onSlideSwipe: if (page.slide) page.movePage(page.pageIndex + direction)
                onBackRequested: page.back()
                onHeightChanged: if (editorInput.activeFocus) caretTimer.restart()
            }

            Repeater {
                model: page.pdf && page.editing ? page.missingPdfFields : []
                delegate: Rectangle {
                    parent: canvas
                    z: 4
                    color: "transparent"
                    border.width: 1
                    border.color: Theme.errorColor
                    readonly property point first: canvas.viewportPoint(modelData)
                    readonly property point last: canvas.viewportPoint({page: modelData.page,
                        x: modelData.x + modelData.width, y: modelData.y + modelData.height})
                    x: first.x
                    y: first.y
                    width: Math.max(0, last.x - first.x)
                    height: Math.max(0, last.y - first.y)
                    visible: width > 0 && height > 0 && first.x + width > 0
                        && first.y + height > 0 && first.x < canvas.width && first.y < canvas.height
                }
            }

            Rectangle {
                parent: canvas
                readonly property var field: page.doc.pdfField && page.doc.pdfField.id ? page.doc.pdfField : page.focusedPdfField
                readonly property point start: field && field.id ? canvas.viewportPoint(field) : Qt.point(-1, -1)
                readonly property point end: field && field.id
                    ? canvas.viewportPoint({page: field.page, x: field.x + field.width, y: field.y + field.height}) : start
                x: start.x
                y: start.y
                width: Math.max(0, end.x - start.x)
                height: Math.max(0, end.y - start.y)
                visible: page.pdf && width > 0 && height > 0
                color: "transparent"
                border.width: 2
                border.color: field && (field.empty || field.validation) ? Theme.errorColor : Theme.highlightColor
                z: 5
            }

            PdfInkOverlay {
                anchors.fill: canvas
                paper: canvas
                mode: page.pdf && page.editing ? page.inkMode : ""
                ink: page.inkColour
                widthMm: page.inkWidth
                z: 8
                onDismiss: page.inkMode = ""
                onStroke: office.edit("pdfStroke", [page, points, ink, widthMm, mode === "erase"])
            }

            DrawingHandles {
                anchors.fill: canvas
                paper: canvas
                lockAspect: page.lockObjectAspect || !!(drawing && drawing.preserveAspect)
                crossPages: page.doc.kind === "word" && page.continuous && page.selectingObjects
                z: 7
                drawing: page.editing && !page.cellEditing && !page.placement && !page.inkMode && !page.composing
                    ? (page.doc.drawings || [])[0] || null : null
                enabled: !office.busy && !page.activePanel
                onDragFinished: {
                    if (page.pdf)
                        office.edit("pdfTransformObject", [start.page, start.x, start.y, finish.x, finish.y, handle, keepRatio])
                    else
                        office.edit("objectDrag", [start.page, start.x, start.y, finish.x, finish.y, finish.page, handle, keepRatio])
                }
            }

            DocumentInput {
                id: editorInput
                objectName: "documentInput"
                x: canvas.x + page.cursorRect.x
                y: canvas.y + page.cursorRect.y
                width: page.cursorRect.width
                height: page.cursorRect.height
                enabled: page.opened && page.editing && !page.sheet && !page.source && !page.composing
                         && !page.selectingObjects && (!page.pdf || !!page.doc.pdfTyping || !!((page.doc.pdfField || {}).text))
                textContext: page.wordEditing ? (page.doc.inputContext || ({})) : ({})
                onReplacementRequested: office.input("replaceWordInput", [context, start, end, text])
                onCommitted: office.input("typeText", [text])
                onPasteRequested: page.pasteDocumentText()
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
                onReadingChanged: page.snapshotPosition()
                onBackRequested: page.back()
                onSearchRequested: page.openPanel(page.editing ? "Find and replace" : "Find text", sourceFind)
                onLineRequested: pageStack.push(sourceLineJump)
                onSaveRequested: page.saveDocument()
            }

            Column {
                id: documentFooter
                z: 9
                anchors.bottom: parent.bottom
                anchors.bottomMargin: Theme.paddingSmall
                width: parent.width

                Button {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: office.busy && office.conversionActive === true
                    text: qsTranslate("OfficeFish", "Cancel conversion")
                    onClicked: office.cancelConversion()
                }

                Label {
                    x: Theme.horizontalPageMargin
                    width: parent.width - 2 * x
                    visible: (!page.opened && office.busy) || !!page.message || page.selectionStep > 0 || page.placingNote
                    color: !office.busy && page.errorMessage ? Theme.errorColor : Theme.secondaryColor
                    font.pixelSize: Theme.fontSizeSmall
                    text: !page.opened && office.busy ? qsTranslate("OfficeFish", "Opening…")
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
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: parent.width - Theme.paddingMedium
                                height: Theme.paddingSmall / 3
                                visible: !!modelData.tabColour
                                color: visible ? "#" + modelData.tabColour : "transparent"
                            }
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

                SlideFilmstrip {
                    width: parent.width
                    visible: page.opened && page.slide && !page.composing
                    slides: page.doc.slides || []
                    currentIndex: page.pageIndex
                    onSelected: page.movePage(index)
                }

                Row {
                    width: parent.width
                    visible: page.slide && !page.editing
                    height: visible ? implicitHeight : 0
                    CompactButton {
                        width: parent.width / 2
                        text: "Slides"
                        onClicked: page.showSlideBrowser()
                    }
                    CompactButton {
                        width: parent.width / 2
                        text: "Speaker notes"
                        enabled: page.editing || !!((page.doc.slides || [])[page.pageIndex] || {}).notes
                        onClicked: page.openPanel("Speaker notes", speakerNotes)
                    }
                }

                ToolRow {
                    title: "Copy selected text"
                    visible: page.opened && page.pdf && !page.editing && !!page.doc.pdfTextSelected
                    enabled: !office.busy
                    onClicked: office.edit("copyText", [])
                }

                DocumentActions {
                    id: actionBar
                    width: parent.width
                    visible: page.opened && (page.editing || !page.doc.readOnly || page.doc.pdfCanEdit)
                    editing: page.editing
                    ready: page.opened && !office.busy && !page.composing && (!page.doc.readOnly || page.doc.pdfCanEdit)
                    canSave: page.opened && !office.busy
                    source: page.source
                    pdf: page.pdf
                    showFormatting: page.pdf || page.canFormat
                    formatting: page.pdf ? !!page.doc.pdfTyping : page.canFormat
                    canSelectObjects: !page.source && !page.doc.delimited && page.doc.format !== "txt"
                    selecting: page.selectingObjects
                    saveText: page.doc.copyRequired ? "Save copy" : qsTranslate("OfficeFish", "Save")
                    format: page.doc.formatting || ({})
                    canUndo: page.source ? sourceEditor.canUndo : !!page.doc.canUndo
                    canRedo: page.source ? sourceEditor.canRedo : !!page.doc.canRedo
                    canDelete: page.canDeleteSelection
                    onDeleteSelection: page.withCommittedCell(function() { page.selectionAction("delete") })
                    onEdit: page.startEditing()
                    onSave: page.saveDocument()
                    onTools: page.withCommittedCell(page.openEditingTools)
                    onShowFormat: page.withCommittedCell(function() { page.openPanel(qsTranslate("OfficeFish", "Format"), formatPage) })
                    onShowComments: page.openPanel("Comments", pdfCommentsMenu)
                    onPickSize: page.withCommittedCell(page.chooseQuickSize)
                    onToggleSelection: page.withCommittedCell(page.toggleObjectSelector)
                    onChange: {
                        Qt.inputMethod.commit()
                        var editCommand = command
                        var next = value
                        page.withCommittedCell(function() { office.edit(editCommand, [next]) })
                    }
                    onUndo: {
                        Qt.inputMethod.commit()
                        if (page.source) sourceEditor.undoText()
                        else page.withCommittedCell(function() { office.edit("undo", []) })
                    }
                    onRedo: {
                        Qt.inputMethod.commit()
                        if (page.source) sourceEditor.redoText()
                        else page.withCommittedCell(function() { office.edit("redo", []) })
                    }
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
                    property bool regex: false
                    property string feedback: ""
                    readonly property bool ready: query.text.length > 0 && !office.busy

                    function resetPreview() {
                        sourceEditor.clearReplacementPreview()
                        pendingCount = 0
                        feedback = ""
                    }

                    function find(forward) {
                        Qt.inputMethod.hide()
                        resetPreview()
                        feedback = sourceEditor.findText(query.text, forward, matchCase, whole, regex)
                    }

                    function replace(all) {
                        Qt.inputMethod.hide()
                        if (all && !pendingCount) {
                            var plan = sourceEditor.previewReplacement(query.text, replacement.text, matchCase, whole, regex)
                            pendingCount = plan.count || 0
                            feedback = plan.error || (pendingCount
                                ? "Replace %1 matches?\nExample: ‘%2’ → ‘%3’".arg(pendingCount).arg(plan.before).arg(plan.after)
                                : "No matching text")
                            return
                        }
                        var result = sourceEditor.replaceText(query.text, replacement.text, all, matchCase, whole, regex)
                        pendingCount = 0
                        feedback = result.error || (result.count ? "%1 replaced".arg(result.count) : "Select a matching result first")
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
                        ToolRow {
                            title: "Regular expression"
                            selected: search.regex
                            detail: selected ? "On" : "Off"
                            onClicked: { search.regex = !selected; search.resetPreview() }
                        }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            visible: search.regex && page.editing
                            text: "Use $1 or ${name} to insert a captured group, and $$ for a dollar sign."
                            wrapMode: Text.Wrap
                            color: Theme.secondaryColor
                            font.pixelSize: Theme.fontSizeSmall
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
                            textFormat: Text.PlainText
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
                id: presenterPage
                PresentationPage {}
            }
            Component {
                id: pdfOutline
                PdfOutlinePage { onSelected: page.showPdfPoint(item, true) }
            }
            Component {
                id: pdfFormPage
                PdfFormsPage {
                    onSelected: {
                        page.focusedPdfField = field
                        page.showPdfPoint(field, true)
                    }
                    onMoveFocus: {
                        page.focusedPdfField = null
                        page.openEditorAfterPoint = direction !== "clear"
                        office.edit("pdfFocusField", [direction])
                    }
                }
            }
            Component { id: pdfInkColour; ColourPage {} }
            Component { id: pdfDrawingStyles; DrawingStylePage {} }
            Component { id: pdfInkWidth; MeasurementDialog {} }
            function pdfAction(name) {
                if (!controlsEnabled || !editing || !pdf)
                    return
                stopDocumentInput()
                placement = ""
                placingNote = false
                selectionStep = 0
                if (name === "draw" || name === "erase") {
                    selectingObjects = false
                    inkMode = inkMode === name ? "" : name
                    hidePanel()
                    return
                }
                inkMode = ""
                if (name === "text") {
                    selectingObjects = false
                    hidePanel()
                    placement = "pdfText"
                    message = "Tap the page to place text"
                } else if (name === "sign") {
                    hidePanel()
                    pageStack.push(drawSignature)
                } else if (name === "forms") {
                    hidePanel()
                    pageStack.push(pdfFormPage, {editing:true})
                } else if (name === "format") {
                    office.edit("formatDetails", [])
                    openToolSubmenu("PDF text format", pdfTextFormatPanel)
                } else if (name === "pages") {
                    hidePanel()
                    pageStack.push(organisePdfPages, {currentSlide:pageIndex})
                } else if (name === "objects") {
                    openToolSubmenu("PDF objects", pdfObjects)
                } else {
                    openPanel("PDF tools", pdfTools)
                }
            }

            Component {
                id: organisePdfPages
                SlideListPage {
                    pdf: true
                    organising: true
                    onSelected: page.movePage(slideIndex)
                    onEditExisting: {
                        page.movePage(slideIndex)
                        pageStack.push(pdfPageDialog)
                    }
                }
            }

            Component {
                id: pdfObjects
                SilicaFlickable {
                    contentHeight: objectRows.height
                    clip: true
                    Column {
                        id: objectRows
                        width: parent.width
                        ToolRow { title: "Insert picture"; onClicked: { page.hidePanel(); pageStack.push(picturePicker) } }
                        ToolRow { title: "Take a photo"; onClicked: { page.hidePanel(); page.takePicture() } }
                        Repeater {
                            model: [{label:"Rectangle", id:"rect"}, {label:"Ellipse", id:"ellipse"},
                                    {label:"Arrow", id:"rightArrow"}, {label:"Triangle", id:"triangle"}]
                            delegate: ToolRow {
                                title: modelData.label
                                onClicked: {
                                    page.hidePanel()
                                    page.selectingObjects = true
                                    office.edit("pdfShape", [modelData.id, page.pageIndex])
                                }
                            }
                        }
                        ToolRow {
                            title: "Style and order selected object"
                            enabled: !!page.doc.pdfDrawing
                            onClicked: pageStack.push(pdfDrawingStyles)
                        }
                        ToolRow {
                            title: "Delete selected object"
                            enabled: page.canDeleteSelection
                            onClicked: page.selectionAction("delete")
                        }
                    }
                    VerticalScrollDecorator {}
                }
            }

            Component {
                id: pdfTools
                SilicaFlickable {
                    implicitHeight: pdfRows.height + Theme.paddingLarge
                    contentHeight: implicitHeight
                    clip: true
                    Column {
                        id: pdfRows
                        width: parent.width
                        Loader { width: parent.width; sourceComponent: clipboardTools }
                        SectionTitle { text: "Insert" }
                        ToolRow { title: "Text box"; onClicked: page.pdfAction("text") }
                        ToolRow { title: "Draw a signature"; onClicked: page.pdfAction("sign") }
                        ToolRow { title: "Shapes and pictures"; onClicked: page.pdfAction("objects") }
                        ToolRow { title: "Draw a line"; onClicked: page.beginConnector() }
                        SectionTitle { text: "Edit" }
                        ToolRow { title: "Form fields"; onClicked: page.pdfAction("forms") }
                        ToolRow { title: "Organise pages"; onClicked: page.pdfAction("pages") }
                        ToolRow {
                            title: "Format text box"
                            visible: !!page.doc.pdfTextBox
                            onClicked: page.pdfAction("format")
                        }
                        ToolRow {
                            title: "Style selected object"
                            visible: !!page.doc.pdfDrawing
                            onClicked: pageStack.push(pdfDrawingStyles)
                        }
                        ToolRow {
                            title: "Rotate selected object"
                            visible: !!page.doc.pdfDrawing || !!page.doc.pdfTextBox
                            onClicked: { page.hidePanel(); office.edit("rotatePdfObject", [90]) }
                        }
                        ToolRow {
                            title: "Rotate selected field"
                            visible: !!page.doc.pdfLayoutField
                            onClicked: { page.hidePanel(); office.edit("rotatePdfField", [90]) }
                        }
                        ToolRow {
                            title: "Delete selected object or annotation"
                            visible: page.canDeleteSelection
                            onClicked: page.selectionAction("delete")
                        }
                        SectionTitle { text: "Ink" }
                        ToolRow {
                            title: "Pen colour"
                            detail: "#" + page.inkColour
                            onClicked: pageStack.push(pdfInkColour, {title:title, currentValue:page.inkColour, resetText:"Default",
                                choose:function(value) { page.inkColour = value || "3053A4" }})
                        }
                        ToolRow {
                            title: "Pen width"
                            detail: page.inkWidth + " mm"
                            onClicked: {
                                var dialog = pageStack.push(pdfInkWidth, {title:title, firstLabel:"Width (mm)", initialFirst:page.inkWidth,
                                    minimum:0.1, maximum:10})
                                dialog.applied.connect(function(value) { page.inkWidth = value })
                            }
                        }
                        ToolRow { title: "Draw freehand"; onClicked: page.pdfAction("draw") }
                        ToolRow { title: "Erase ink"; onClicked: page.pdfAction("erase") }
                    }
                    VerticalScrollDecorator {}
                }
            }
            Component {
                id: pdfCommentsMenu
                Column {
                    ToolRow { title: "Comments on this document"; onClicked: { page.hidePanel(); pageStack.push(notesPage) } }
                    ToolRow {
                        title: "Place a comment"
                        onClicked: {
                            page.hidePanel()
                            page.stopDocumentInput()
                            page.selectingObjects = false
                            page.inkMode = ""
                            page.placingNote = true
                        }
                    }
                    ToolRow {
                        title: "Comment on selected text"
                        enabled: !!page.doc.pdfTextSelected
                        onClicked: { page.hidePanel(); page.startComposer("noteSelection") }
                    }
                    ToolRow {
                        title: "Mark up selected text"
                        enabled: !!page.doc.pdfTextSelected
                        onClicked: page.openToolSubmenu(title, pdfSelectionPanel)
                    }
                    ToolRow { title: "Annotations"; onClicked: { page.hidePanel(); pageStack.push(pdfAnnotationPage) } }
                }
            }
            Component {
                id: drawSignature
                SignatureDialog {
                    onDrawn: {
                        if (page.pdf) {
                            page.signatureImage = image
                            page.placement = "signature"
                            page.message = "Tap the page to place the signature"
                        } else {
                            page.selectingObjects = true
                            office.edit("placeSignature", [page.pageIndex, image])
                        }
                    }
                }
            }
            Component {
                id: slideTools
                SlideTools {
                    slideIndex: page.pageIndex
                    selectionMenu: clipboardTools
                    onShowSlideList: page.showSlideBrowser()
                    onShowNotes: page.openPanel("Speaker notes", speakerNotes)
                    onEditSlide: page.editSlide(command, args)
                    drawConnector: page.beginConnector
                    onTakePicture: { page.hidePanel(); page.takePicture() }
                    onPickPicture: {
                        page.hidePanel()
                        pageStack.push(picturePicker)
                    }
                }
            }
            Component {
                id: editSpeakerNotes
                Dialog {
                    id: notesDialog
                    property string initialNotes
                    canAccept: !office.busy && noteText.text !== initialNotes
                    onAccepted: page.editSlide("setNotes", [noteText.text])
                    SilicaFlickable {
                        anchors.fill: parent
                        contentHeight: fields.height
                        Column {
                            id: fields
                            width: parent.width
                            DialogHeader { title: "Edit speaker notes"; acceptText: "Apply" }
                            TextArea {
                                id: noteText
                                width: parent.width
                                label: "Notes for slide %1".arg(page.pageIndex + 1)
                                text: notesDialog.initialNotes
                                wrapMode: TextEdit.Wrap
                                softwareInputPanelEnabled: true
                            }
                        }
                        VerticalScrollDecorator {}
                    }
                }
            }
            Component {
                id: speakerNotes
                SilicaFlickable {
                    id: speaker
                    readonly property string notes: ((page.doc.slides || [])[page.pageIndex] || {}).notes || ""
                    implicitHeight: noteRows.height + Theme.paddingMedium
                    contentHeight: implicitHeight
                    clip: true
                    Column {
                        id: noteRows
                        width: parent.width
                        ToolRow {
                            title: "Edit speaker notes"
                            visible: page.editing
                            enabled: !office.busy
                            onClicked: pageStack.push(editSpeakerNotes, {initialNotes: speaker.notes})
                        }
                        Label {
                            x: Theme.horizontalPageMargin
                            width: parent.width - 2 * x
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            text: speaker.notes || "No notes on this slide"
                        }
                    }
                    VerticalScrollDecorator {}
                }
            }

            Component {
                id: pdfSelectionPanel
                SilicaFlickable {
                    implicitHeight: selectionRows.height + Theme.paddingMedium
                    contentHeight: implicitHeight
                    clip: true
                    Column {
                        id: selectionRows
                        width: parent.width
                        ToolRow {
                            title: "Copy text"
                            onClicked: { page.hidePanel(); office.edit("copyText", []) }
                        }
                        ToolRow {
                            title: "Note on selection"
                            visible: page.editing
                            onClicked: { page.hidePanel(); page.startComposer("noteSelection") }
                        }
                        Repeater {
                            model: [{label:"Highlight", kind:"highlight", colour:"FFEB3B"},
                                {label:"Underline", kind:"underline", colour:"3164B4"},
                                {label:"Strike through", kind:"strikeout", colour:"AB313D"}]
                            delegate: ToolRow {
                                title: modelData.label
                                visible: page.editing
                                onClicked: {
                                    var kind = modelData.kind
                                    var initial = modelData.colour
                                    pageStack.push(pdfInkColour, {title: title + " colour", currentValue: page.markColours[kind] || initial, resetText:"Default",
                                        choose: function(value) {
                                            page.hidePanel()
                                            var colour = value || initial
                                            var next = {}
                                            Object.keys(page.markColours).forEach(function(key) {
                                                next[key] = page.markColours[key]
                                            })
                                            next[kind] = colour
                                            window.pdfMarkColours = next
                                            office.edit("pdfMarkup", [kind, colour])
                                        }})
                                }
                            }
                        }
                    }
                    VerticalScrollDecorator {}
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
                onDismiss: page.hidePanel(true)
            }
        }
    }
}
