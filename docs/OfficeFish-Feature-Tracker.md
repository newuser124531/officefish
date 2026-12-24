# OfficeFish feature tracker

**Baseline:** OfficeFish 0.2.3 and main at commit 59b41ee, reviewed on 22 December 2026. **Target:** a native Sailfish OS office suite with offline viewing, editing, creation and export. The tables retain that baseline. The reviews record implementation, acceptance checks and additions to the tracker.

[0.2.20 review](#0220-review) · [0.2.19 review](#0219-review) · [0.2.17 review](#0217-review) · [0.2.16 review](#0216-review) · [0.2.15 review](#0215-review) · [0.2.13 review](#0213-review) · [0.2.12 review](#0212-review) · [0.2.11 review](#0211-review) · [0.2.10 review](#0210-review) · [0.2.9 review](#029-review) · [0.2.8 review](#028-review) · [0.2.7 review](#027-review) · [0.2.6 review](#026-review) · [Functional features](#functional-features) · [UI and UX improvements](#ui-and-ux-improvements) · [Verification and release](#verification-and-release) · [File-format compatibility](#file-format-compatibility) · [Feasibility limits](#feasibility-limits) · [References](#references)

## 0.2.20 review

| Workflow | Status | Acceptance |
| --- | --- | --- |
| PDF shape moves and fill, spreadsheet chart moves, and word-processing picture anchors | Verify | Save and reopen after each edit. Check undo, rotated pages, and protected objects. |
| Home and editing controls | Verify | Confirm the home heading on launch, the full hit areas, and the native back swipe from a Tools submenu. |

## 0.2.19 review

| Workflow | Status | Acceptance |
| --- | --- | --- |
| PDF text, geometry and object deletion | Verify | Type in a new text box. Adjust a line and signature. Delete a selected ink stroke. Save and reopen on the Jolla. |
| Text and object selection | Verify | Move a floating shape across an ODT page break, adjust a PPTX text box, and test copy, cut, paste and delete in each editor. |
| Page and slide order | Verify | Drag a PDF page and a PPTX slide through a long thumbnail list, then save and reopen. |
| Tools search, back swipe, chart access and batch recovery | Verify | Check both orientations and the stock Sailfish keyboard. Follow the workflows in [Device testing](Device-testing.md). |
| Clipboard exchange between files | Partial | Plain text uses the system clipboard. Formatted content and objects retain their format within the same editing session. |

## 0.2.17 review

| Target | Status | Acceptance |
| --- | --- | --- |
| #124–#125 | Verify | Test the icon row, Tools and Format, and the PDF Comments panel in portrait and landscape. Check that drawing selection and keyboard focus are independent. |
| #078–#080, #140 | Verify | Type in a new free-text annotation. Move and resize drawings and an editable field, rotate it, and reopen the result in an independent reader. Test rotated pages, undo, and selecting a field without changing its value. |
| Drawn signatures in text documents | Verify | Insert a transparent drawing in a DOCX and ODT, drag it, resize it, and reopen. |
| Cross-editor geometry | Partial | PDF fields and supported drawings have selection and transform controls. Complex groups, unsupported annotation subtypes, and device gesture precision remain open. |

See [FjordOffice compatibility](FjordOffice-compatibility.md) and
[Device testing](Device-testing.md).

## 0.2.16 review

This release prioritises offline slide authoring and workbook data tools.
**Verify** marks a workflow implemented for acceptance testing. **Partial**
marks a tracker target with remaining feature work.

| Target | 0.2.16 | Evidence and remaining work |
| --- | --- | --- |
| #061, #064 | Verify | Scroll through the slide filmstrip, jump to thumbnails, and use visual layouts for new and existing slides. Verify portrait, landscape and placeholder focus. |
| #065, #067–#068 | Partial | Insert and style slide tables, insert symbols and installed SmartArt, preview and apply installed designs, select theme colours, set two standard canvas ratios and set solid, gradient or pattern backgrounds. Verify output in PPTX and ODP. Custom dimensions, image backgrounds and SmartArt structure editing remain open. |
| #070–#071 | Verify | Apply fade, push or wipe and manual or timed advance to one slide or the deck. Verify delay, hidden slides, next-slide preview and notes in slideshow. Additional transition effects remain open. |
| #069, #075 | Open | Master editing, slide fields, object animation and embedded media need native editor controls and offline playback and round-trip checks. |
| #038, #048 | Partial | Enter commits and advances in the workbook. The function picker puts matching names first. A full function-argument wizard, dependency tracing and calculation controls remain open. |
| #046–#047 | Partial | Sort selected data with headings and up to two keys, filter by the selected value and create a structured table. Rich filter criteria, structured table settings and full ODS fidelity checks remain open. |
| #049–#051 | Partial | Apply data bars, colour scales and icon sets, set or clear common validation rules, and create, navigate and remove named ranges. Fine-grained conditional rule editing, validation prompt and error editing, and named-range editing and scope controls remain open. |
| #052–#054 | Partial | Remove duplicates using selected columns, group rows or columns, and create and refresh a basic pivot. Text to columns, subtotals, advanced pivot fields and slicers remain open. |
| #057–#058 | Partial | Set gridlines and print orientation, insert more chart types and edit common chart settings. Touch selection of chart ranges, advanced chart editing and the full print layout controls remain open. |
| #060 | Open | Goal Seek and Solver need undoable native controls and fixtures. |
| #012, #123 | Partial | An interrupted open has a visible retry entry. Recent files show their last-opened time and mark unavailable files. Confirm cancellation, recovery and display on the target device. |
| #158, #166, #168, #176, #182 | Partial | FODT, FODS, FODP and XLSB use conversion routes, and the DjVu alias is recognised. Verify real inputs and converted files. Same-format flat ODF and XLSB writes remain open. |
| Other offline parity | Open | Full document proofing, advanced Word objects, remaining PDF form and page authoring, further format fidelity, and editor translation coverage retain their existing tracker targets. |

See [Device testing](Device-testing.md) for the 0.2.16 acceptance checks.

## 0.2.15 review

| Target | 0.2.15 | Jolla acceptance checks |
| --- | --- | --- |
| Word ribbon, #124–#125 | Verify | Switch between portrait and landscape with a selection. Enter and exit the ribbon with the keyboard open. Select a table, picture, footnote and header. The separate specialist tools and command catalogue are still available. |
| Word formatting, #022–#025, #028, #032 | Verify | Apply a theme colour, change the theme, drag to insert a table and try all six page-number positions. Verify paragraph pagination, notes, margins and paper sizes in reopened DOCX and ODT. |
| Word keyboard, #122 | Verify | Type, compose and accept keyboard suggestions in a paragraph. Move the caret or change the selection while typing and confirm a stale replacement leaves existing text alone. Check manual Shift and mixed case. |
| Word font organisation and exports | Verify | Search document, recently used and available fonts. Export the same page as RTF and TXT and open both copies. |
| PDF viewing, #137–#139 | Verify | Open a long PDF, double-tap to zoom and enter editing far from page one. Compare reading latency and memory, and check scroll/page transitions and the reading anchor. |
| PDF toolbar, #080, #095–#096, #140 | Verify | Place, move, resize and delete a signature and picture. Test text box formatting, all markup modes, pen/eraser and undo/redo. Fill rotated text, list, combo, radio and checkbox fields. Check the missing-field count and reopen in another reader. |
| PDF page organisation | Verify | Insert, rotate, move and delete pages. Confirm form fields and annotations move with their pages and survive save and reopen. Test existing-page text conversion independently. |
| Word advanced proofing and objects | Partial | Word can insert installed SmartArt layouts and has a larger chart type picker. Dictionary-based document proofing, editing SmartArt structure, advanced effects and comment mentions remain open. |
| #087 | Partial | Protected PDFs open for reading and can be copied intact. Editing with protection preserved remains open. |

## 0.2.13 review

| Target | 0.2.13 | Evidence and remaining work |
| --- | --- | --- |
| #012 | Partial | The native worker can cancel x2t during open, save, export and print preparation. Host checks cover cancellation, exit status, retry and shutdown. Test cancellation on the Jolla with a large document and confirm failed saves preserve changes. In-process layout and rendering run to completion. |
| #087 | Partial | Password-protected PDFs open for reading and can be copied without changing their contents. Edits remain disabled until a save path can preserve the source PDF’s credentials and permissions. |
| Companion app languages | Partial | The 47 language choices and system-following preference match AtlasFish and DriveFish. The library and common actions are localised. Deeper editor menus, right-to-left layout and device typography still need checking. |

## 0.2.12 review

See [FjordOffice compatibility](FjordOffice-compatibility.md) for the 0.28 comparison.

| Target | 0.2.12 | Evidence and remaining work |
| --- | --- | --- |
| #004 | Verify | Save a copy into a chosen folder, including byte-for-byte copies of read-only examples. Check new and existing destination names on the Jolla. |
| #013 | Partial | Set or change the save password of DOCX, XLSX and PPTX. The export guard rejects unexpected unprotected OOXML. Check password changes, reopening and recovery on the Jolla. |
| #027 | Verify | Word reader taps follow web links after confirmation and navigate internal bookmarks, including hidden heading anchors. Host command tests cover the bookmark route. |
| #032 | Partial | Set and remove a plain text watermark. The native SDK smoke checks a saved DOCX. Image watermarks and richer appearance controls remain open. |
| #097 | Partial | Restore a selected picture to its original proportions within the current page margins. Check the resulting size after undo and reopening. |
| #130 | Verify | The library opens installed examples, including a PDF form, XPS and DjVu. About shows bundled licence notices locally. |
| #132 | Verify | Search and replace in a bar above the open document. Results remain visible in the reader. Check focus, wrapping results and undo on the phone. |
| #155, #157, #164, #167, #173–#175 | Partial | Add the FjordOffice macro, template and slideshow variants. The native editing route writes a standard-format copy and preserves the original. The SDK smoke probes the newly recognised formats. |
| #182 | Partial | Read XPS, OpenXPS and DjVu using the pinned native reader. Text, links and contents depend on the file. The host checks detection and selection geometry. Test all four extensions on the phone. |

## 0.2.11 review

| Target | 0.2.11 | Evidence and remaining work |
| --- | --- | --- |
| #008 | Verify | Start from an existing DOCX, ODT, XLSX, ODS, PPTX or ODP and edit a new file. Staging checks the source and refuses existing destinations. On the Jolla, create copies across all six formats, save edits and reopen both files. |
| #071 | Verify | Present full-screen from the first or current slide. Navigation skips hidden slides and supports swipes, keyboard shortcuts, notes and elapsed time. Host tests cover hidden boundaries and empty decks. Verify rotation, touch and keyboard focus on the Jolla. |
| #073 | Partial | Export the whole presentation or a range as an A4 PDF handout with four visible slides per sheet. Host tests cover page rollover and preservation after a failed render. Handouts with printed speaker notes are still open. |
| #114 | Partial | Code and static HTML preview share the local editor. The preview and its PDF output keep common structural tags and strip external resources, scripts, stylesheets and attributes. Host fixtures cover malformed markup and external resource references. CSS fidelity and local assets remain open. |
| #145 | Verify | The app-grid launch passed for 0.2.10 on the Jolla. Repeat after upgrading and exercise the template, presentation, handout and HTML workflows. |

## 0.2.10 review

The Jolla launch log for 0.2.9-2 showed that the speaker notes field set a
property unsupported by Silica. The field now uses Silica's built-in
plain-text behaviour. For #145, open the updated app from the app grid,
then edit and save a multiline speaker note in a presentation.

## 0.2.9 review

The update fixes repeated automatic capitalisation in the native document editor and streamlines creating, pasting and printing a document. The first ARM64 build passed the input and ODT-to-PDF checks. RPM revision 2 repairs the rotated PDF test and native widget rendering. Full packaging and device acceptance still need a run. Four forum requests are now numbered #199–#202.

| Target | 0.2.9 | Evidence and remaining work |
| --- | --- | --- |
| #003 | Verify | Create document opens the new file for editing and offers Untitled when the filename is left empty. Check the ODT path after confirming or cancelling replacement. [Forum post 2](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/2) · [Forum post 25](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/25) |
| #005 | Verify | Print uses the current edits and opens the Sailfish sharing sheet with the PDF. Select SeaPrint on the phone and verify the pasted paragraphs on the printed page. [Forum post 25](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/25) |
| #122 | Verify | Native document input disables automatic uppercase while retaining manual Shift and IME composition. The host test checks both. Reproduce the report with the blank R7-Documents DOCX and English and German keyboards on Sailfish OS 5.2.0.23. [Forum post 31](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/31) |
| #126 | Partial | The word editor's Paste button and hardware paste shortcut share the plain-text path. SDK checks exercise multi-paragraph paste, undo and PDF output. Rich clipboard interoperability remains open. |
| #140 | Verify | RPM revision 2 passes the rotated form script to the SDK by its real path. The test checks field geometry, the numeric range rule and annotations, and fails on drawing errors. The native viewer renders form widgets from their properties. Confirm the test and the rotated view on the device. |
| #199 | Missing | Jolla Harbour validation and submission are tracked. [Forum post 35](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/35) |
| #200 | Missing | Harpoon Store catalogue discovery and installation from the listing are tracked. [Forum post 9](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/9) |
| #201 | Missing | Public GitHub issue and contribution workflow is tracked. [Forum post 35](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/35) |
| #202 | Missing | Task-based first-time Sailfish usability testing is tracked. [Forum post 14](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/14) · [Forum post 35](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/35) |

## 0.2.8 review

**65 Verify and 7 Partial across 72 feasible P0 and P1 targets.** Verify indicates that the main workflow is available for acceptance testing. The ARM64 build and Jolla checks are pending. P2 worksheet comments were implemented first. Independent fixture checks are recorded under #151.

| Target | 0.2.8 | Evidence and remaining work |
| --- | --- | --- |
| #001 | Verify | Shared registry, desktop MIME check and 93 host routes pass. Exercise installed picker and chooser. |
| #002 | Verify | Fixture checks cover upper-case names, mismatches and ZIP/compound routing. Check manual text and unknown-file flows on the Jolla. |
| #003 | Verify | Grouped New file picker and confirmed duplicate replacement are wired. Reopen each created format on the phone. |
| #005 | Verify | PDF range, PNG, sharing and printing have entry points. Check visual range fidelity and a print target. |
| #006 | Verify | Password prompt and retry are wired. Run the SDK missing/wrong/right password matrix and check the existing file on the phone. |
| #007 | Verify | Tests cover decimal conversion, multiline records and truncated UTF-16 previews. Confirm the preview and actual import on the Jolla. |
| #009 | Verify | Atomic private checkpoints, restore, copy and discard. Host tests cover previous generation retention, path safety and a missing original. Kill and reopen each editor kind. |
| #010 | Partial | Rechecks canonical paths, file identity, fingerprints and staging writes. Host failures cover an external writer, name collision and symlink swap. A competing process can still change the file between the last check and commit. Check removable storage. |
| #016 | Verify | All caps, small caps, case and character spacing are exposed. Check mixed formatting and same-format reopening. |
| #017 | Verify | Word uses the SDK format clipboard and a single undo action. Check fonts, alignment and list formatting on Jolla and reopen a saved DOCX. |
| #019 | Verify | Before/after spacing and indentation controls are wired. Verify hanging indents and precise units in DOCX and ODT. |
| #020 | Verify | Shading and direction controls are wired. Check mixed-direction selections and the caret with the Jolla keyboard. |
| #021 | Verify | Custom bullet markers, list level controls and a chosen restart number join the number and multilevel styles. Verify nested DOCX and ODT lists after reopening. |
| #022 | Verify | Paper settings, physical margins and orientation are exposed. Check multi-section output and preservation. |
| #023 | Partial | Current-section column count and gap, odd/even breaks and an End columns here action. The latter uses a continuous section break. Independent balancing settings and multi-section cross-format fidelity remain. |
| #024 | Verify | Page count fields, section page-number restart and header/footer distances join the existing editing and first-page and odd/even options. Check field values and variant placement after saving. |
| #025 | Verify | Previous and next navigation for footnotes and endnotes is wired, alongside reference return, insertion, conversion and numbering. Check the numbered notes in saved DOCX and ODT files. |
| #027 | Verify | Insert, change or remove web, email and bookmark links and insert common symbols. External destinations require confirmation. Check target and link text after saving. |
| #028 | Verify | A quick table-size grid complements exact dimensions. SDK-rendered style previews drive table insertion and styling existing tables. Check layout in reopened DOCX and ODT. |
| #029 | Verify | The SDK revision list filters by author and selects the exact change. Check selection, accept/reject and saved DOCX with multiple authors. |
| #030 | Verify | Anchored comments, editing, replies, resolve/reopen and deletion are wired. Check ODT reopening and anchors in a second reader. |
| #039 | Verify | Clipboard modes, plain-text rectangle transpose and drag fill are wired. Verify copied formulas, relative references, numeric values and intentional blanks in installed XLSX and ODS. |
| #040 | Verify | Workbook cell style selection now shows SDK-rendered previews. Verify alignment, borders, fills and style fidelity in XLSX and ODS. |
| #041 | Verify | Merge checks warn about possible value loss and allow undo and unmerge. Check real ranges in XLSX and ODS. |
| #043 | Verify | Drag sizing joins numeric, hide/show and insert-before/after controls. Adds auto-fit for rows. Compare reopened widths and heights in a second reader. |
| #044 | Verify | Named navigation, duplication, reorder, visibility and tab colour are wired. Worksheet views are retained during a session. Check active cell and viewport after reorder and reopening. |
| #056 | Verify | P2. Add, edit, reply, resolve, delete and jump to worksheet comments. Check XLSX and ODS anchors after row insertion and inspect saved threads in a second reader. |
| #061 | Verify | PPTX and ODP have slide metadata, thumbnails, zoom and swipe. Check native entry points and rotation on the Jolla. |
| #063 | Verify | Add, duplicate, move, hide/show, delete and undo are wired. Check active slide and hidden state in saved files. |
| #064 | Verify | Slide layouts and text boxes can be selected and edited. Check placeholder and keyboard focus on the phone. |
| #066 | Verify | Separate speaker-note editor and text export. Check note placement and text in an independent PPTX and ODP reader. |
| #076 | Verify | Highlight, underline, strikeout, colour and copy are wired. Check rotated and multiline selections in a second PDF reader. |
| #077 | Verify | Pen, stroke preview, width, colour, eraser and undo are connected. Check saved strokes and input latency on the Jolla. |
| #078 | Verify | General annotation list and selection plus text font, size, emphasis and colour controls. Check locked annotations, deletion undo, movement and font fidelity on reopened PDFs. |
| #079 | Verify | Text widgets, list/dropdowns and native checkbox/radio interaction are connected. Check field values and appearance after reopening. |
| #080 | Verify | Draw, clear, place, move, resize and delete a visual signature. Check rotated pages and persistence in another reader. |
| #095 | Partial | Camera capture uses a private file and the local orientation-aware picture decoder. Sailjail grants camera permission at launch; the camera starts on request. Per-use permission and on-device orientation and format checks remain. |
| #096 | Partial | Choose two endpoints for a native connector. The pinned Word SDK omits automatic shape attachment. Verify workbook and slide connector anchors after moving an endpoint object and reopening. |
| #098 | Verify | Column, bar, line, scatter and pie chart controls include titles, workbook ranges and embedded tabular data. Check type support and round trips in each editor. |
| #108 | Verify | Source registry and 93 route fixtures pass. Check native opening and saving of each named source family. |
| #109 | Verify | Custom UTF-8 filenames and extension-based grammars are wired. An arbitrary suffix uses the in-app text route. Check the native chooser for registered types. |
| #112 | Verify | Bounded regex search, captured replacement text, confirmed preview and an atomic undo step are wired. Host checks cover captures, zero-width matches and invalid expressions. Check keyboard interaction on the Jolla. |
| #120 | Verify | Open and save errors distinguish common file and converter failures. Check permission and disk failures on the device. |
| #121 | Verify | Picker, recent items, native D-Bus Open and sharing use shared activation. Exercise concurrent file requests with pending edits on the device. |
| #123 | Verify | Reader positions, source caret and viewport, and the active worksheet and cell range restore across sessions. History removal and clear remain available. Test changed, renamed and hidden sheet cases. |
| #124 | Partial | Shared command catalogue drives the main Tools and Format entry points and the search. Search lists selection-dependent reasons. Individual specialist controls still need catalogue entries. |
| #125 | Verify | Tools follow the editor type and selection. Dismissing the drawer can restore text or PDF input focus. Check caret, viewport and keyboard transitions with a selected range, a table, a picture and a form field. |
| #128 | Verify | Reader controls, save/discard/cancel, Silica back and recovery pages are wired. Check overlays and IME transitions on the Jolla. |
| #132 | Verify | View-only find and Word reading reflow are wired. Check the logical reading anchor through layout changes and rotation. |
| #134 | Verify | Tap/range references and cross-sheet formula entry are wired. Check actual keyboard composition and commit/cancel. |
| #135 | Verify | Row and column headers, select all, range handles and physical keyboard selection are wired. Hits respect a merged anchor and frozen offsets. Check touch and hardware keyboard behaviour on the Jolla. |
| #136 | Verify | Offline function categories, signatures and autocomplete use engine metadata. Syntax checking uses the worksheet parser. Verify entry and recovery of invalid formulas in installed XLSX and ODS. |
| #137 | Verify | Page jumps and mode anchor regressions pass on the host. Check reopening, zoom and editing transition in a long PDF. |
| #138 | Verify | The thumbnail queue now accepts PDF pages. Test PDF thumbnails alongside text search, outlines and image-only behaviour on the Jolla. |
| #139 | Verify | Local destinations, jump-back and explicit external confirmation are wired. Check rotated destinations and editor taps on the Jolla. |
| #140 | Verify | Form field list marks required blanks and invalid values. The rotated fixture checks field rectangles, numeric validation and annotation visibility during RPM packaging. Check actual focus and reset on the Jolla. |
| #141 | Verify | Optional aspect locking applies the SDK resize modifier without changing move gestures. Test the handles across rotation, zoom and frozen panes on the Jolla. |
| #142 | Verify | Adds indentation guides, whitespace rendering, bracket matching and physical keyboard shortcuts with host matching tests. Verify touch selection, zoom and wrap across source languages. |
| #143 | Partial | All 93 suffix fixtures exercise routing. The rotated PDF fixture adds form and annotation checks. LibreOffice opened the DOCX, ODT, XLSX, ODS, PPTX and ODP fixtures. Independent round trips of OfficeFish outputs remain open. |
| #146 | Verify | Dependency pins, release asset checks and published source matching are scripted. Build the ARM64 RPM and test Harpoon upgrade. |
| #148 | Partial | Tests cover failed short writes, interruption, conflicts, symlinks and recovery generations. Real low-storage, conversion failure and concurrent activation checks remain open. |
| #151 | Verify | P2. LibreOffice opened the six rich office input fixtures and rendered them to PDF. MuPDF read the two-page rotated form fixture and its range rule. The pinned Euro-Office engine and Jolla output tests remain open. |
| #152 | Verify | DOCX and ODT create/edit/save and rich fixtures exist. Independent layout fidelity tests are pending on the built RPM. |
| #153 | Verify | RTF create, save and basic formatting are wired. Run the installed round trip and check formatting. |
| #154 | Verify | Legacy DOC imports and edits as a DOCX copy. Check rich DOC source preservation and target output. |
| #161 | Verify | XLSX and ODS create/edit/save and rich fixtures exist. Check workbook contents, structure and formatting independently. |
| #162 | Verify | XLS save checks data and number-formats after reconversion. Build and verify successful and refused conversions on the phone. |
| #163 | Verify | Delimited dialect and encoding regressions pass. Exercise save/reopen from the app. |
| #184 | Verify | TXT aliases and codec fixtures pass. Check BOM and line endings after on-device edits. |
| #185 | Verify | Markdown code and offline formatted preview are present. Check output in a second reader and on the phone. |
| #187 | Verify | Source extension and structural-diagnostic fixtures pass. Exercise supported formats with the Jolla keyboard. |
| #188 | Verify | Source codecs and strict JSON, YAML, TOML, XML and configuration fixtures pass. Exercise files in the installed app. |
| #190 | Verify | The registry covers every listed suffix and the host exercises routing and text byte round trips. Adds shared C-family and patch highlighting. Try each native entry point on the phone. |
| #191 | Verify | Native filename and shebang detection covers common text files, including extensionless Unicode. Extensionless save works and mixed line endings are preserved on matched lines. Host fixtures cover detection and encoding. |

## 0.2.7 review

**10 targets moved from Partial to Verify.** The 72 feasible priority targets now comprise 56 Verify and 16 Partial. Verify means the main implementation is available and the acceptance checks are open. ARM64 build, Harpoon upgrade and Jolla acceptance results are pending.

- Source editing gains bounded regex replacement, filename and shebang recognition, extensionless saves and mixed line-ending preservation.
- Workbook and source views resume across sessions. Word gains layout, numbering and note controls. Tables and cells gain engine-rendered style previews, and object resizing can preserve proportions.

| Target | 0.2.7 | Evidence and remaining work |
| --- | --- | --- |
| #001 | Verify | Shared registry, desktop MIME check and 93 host routes pass. Exercise installed picker and chooser. |
| #002 | Verify | Fixture checks cover upper-case names, mismatches and ZIP/compound routing. Check manual text and unknown-file flows on the Jolla. |
| #003 | Verify | Grouped New file picker and confirmed duplicate replacement are wired. Reopen each created format on the phone. |
| #005 | Verify | PDF range, PNG, sharing and printing have entry points. Check visual range fidelity and a print target. |
| #006 | Verify | Password prompt and retry are wired. Run the SDK missing/wrong/right password matrix and check the existing file on the phone. |
| #007 | Verify | Tests cover decimal conversion, multiline records and truncated UTF-16 previews. Confirm the preview and actual import on the Jolla. |
| #009 | Verify | Atomic private checkpoints, restore, copy and discard. Host tests cover previous generation retention, path safety and a missing original. Kill and reopen each editor kind. |
| #010 | Partial | Fingerprint and destination checks cover normal saves, copies and draft saves. Exercise concurrent external writes, removable storage and converter failure. |
| #016 | Verify | All caps, small caps, case and character spacing are exposed. Check mixed formatting and same-format reopening. |
| #017 | Verify | Word uses the SDK format clipboard and a single undo action. Check fonts, alignment and list formatting on Jolla and reopen a saved DOCX. |
| #019 | Verify | Before/after spacing and indentation controls are wired. Verify hanging indents and precise units in DOCX and ODT. |
| #020 | Verify | Shading and direction controls are wired. Check mixed-direction selections and the caret with the Jolla keyboard. |
| #021 | Verify | Custom bullet markers, list level controls and a chosen restart number join the number and multilevel styles. Verify nested DOCX and ODT lists after reopening. |
| #022 | Verify | Paper settings, physical margins and orientation are exposed. Check multi-section output and preservation. |
| #023 | Partial | Odd and even section breaks and configurable equal-width column spacing are exposed. A balancing control and multi-section round trips remain. |
| #024 | Verify | Page count fields, section page-number restart and header/footer distances join the existing editing and first-page and odd/even options. Check field values and variant placement after saving. |
| #025 | Verify | Previous and next navigation for footnotes and endnotes is wired, alongside reference return, insertion, conversion and numbering. Check the numbered notes in saved DOCX and ODT files. |
| #027 | Verify | Insert, change or remove web, email and bookmark links and insert common symbols. External destinations require confirmation. Check target and link text after saving. |
| #028 | Verify | A quick table-size grid complements exact dimensions. SDK-rendered style previews drive table insertion and styling existing tables. Check layout in reopened DOCX and ODT. |
| #029 | Partial | Selected and all-change actions and display modes are wired. Author filtering and its review UI remain. |
| #030 | Verify | Anchored comments, editing, replies, resolve/reopen and deletion are wired. Check ODT reopening and anchors in a second reader. |
| #039 | Partial | Range fill command is present. Touch fill, paste modes, transpose and area-aware multiline paste remain. |
| #040 | Verify | Workbook cell style selection now shows SDK-rendered previews. Verify alignment, borders, fills and style fidelity in XLSX and ODS. |
| #041 | Verify | Merge checks warn about possible value loss and allow undo and unmerge. Check real ranges in XLSX and ODS. |
| #043 | Partial | Numeric sizing, hide/show, insert/delete and autofit are present. Drag sizing and independent width/height checks remain. |
| #044 | Verify | Named navigation, duplication, reorder, visibility and tab colour are wired. Worksheet views are retained during a session. Check active cell and viewport after reorder and reopening. |
| #061 | Verify | PPTX and ODP have slide metadata, thumbnails, zoom and swipe. Check native entry points and rotation on the Jolla. |
| #063 | Verify | Add, duplicate, move, hide/show, delete and undo are wired. Check active slide and hidden state in saved files. |
| #064 | Verify | Slide layouts and text boxes can be selected and edited. Check placeholder and keyboard focus on the phone. |
| #066 | Verify | Separate speaker-note editor and text export. Check note placement and text in an independent PPTX and ODP reader. |
| #076 | Verify | Highlight, underline, strikeout, colour and copy are wired. Check rotated and multiline selections in a second PDF reader. |
| #077 | Verify | Pen, stroke preview, width, colour, eraser and undo are connected. Check saved strokes and input latency on the Jolla. |
| #078 | Partial | Notes and free-text placement, editing, deletion and drawing handles are connected. A general annotation inspector and free-text styles remain. |
| #079 | Verify | Text widgets, list/dropdowns and native checkbox/radio interaction are connected. Check field values and appearance after reopening. |
| #080 | Verify | Draw, clear, place, move, resize and delete a visual signature. Check rotated pages and persistence in another reader. |
| #095 | Partial | Local picture insertion uses native orientation handling. Camera capture and supported image-format round trips remain. |
| #096 | Partial | Insert common shapes, lines, elbow connectors and text boxes. Connector attachment when moving endpoints and saved coordinates need verification. |
| #098 | Verify | Column, bar, line, scatter and pie chart controls include titles, workbook ranges and embedded tabular data. Check type support and round trips in each editor. |
| #108 | Verify | Source registry and 93 route fixtures pass. Check native opening and saving of each named source family. |
| #109 | Verify | Custom UTF-8 filenames and extension-based grammars are wired. An arbitrary suffix uses the in-app text route. Check the native chooser for registered types. |
| #112 | Verify | Bounded regex search, captured replacement text, confirmed preview and an atomic undo step are wired. Host checks cover captures, zero-width matches and invalid expressions. Check keyboard interaction on the Jolla. |
| #120 | Verify | Open and save errors distinguish common file and converter failures. Check permission and disk failures on the device. |
| #121 | Verify | Picker, recent items, native D-Bus Open and sharing use shared activation. Exercise concurrent file requests with pending edits on the device. |
| #123 | Verify | Reader positions, source caret and viewport, and the active worksheet and cell range restore across sessions. History removal and clear remain available. Test changed, renamed and hidden sheet cases. |
| #124 | Partial | Searchable common commands show applicable editors and disabled reasons. Move all specialist actions into the shared command catalogue. |
| #125 | Partial | Format, PDF, slide and workbook panels are contextual. Complete selection-aware actions and keyboard focus checks remain. |
| #128 | Verify | Reader controls, save/discard/cancel, Silica back and recovery pages are wired. Check overlays and IME transitions on the Jolla. |
| #132 | Verify | View-only find and Word reading reflow are wired. Check the logical reading anchor through layout changes and rotation. |
| #134 | Verify | Tap/range references and cross-sheet formula entry are wired. Check actual keyboard composition and commit/cancel. |
| #135 | Partial | Touch selection, headers and range addressing are present. Keyboard extension and merged/frozen hit testing need further work. |
| #136 | Partial | The engine-backed picker and inline formula suggestions are wired. Function categories, argument hints and actionable formula diagnostics remain. |
| #137 | Verify | Page jumps and mode anchor regressions pass on the host. Check reopening, zoom and editing transition in a long PDF. |
| #138 | Verify | The thumbnail queue now accepts PDF pages. Test PDF thumbnails alongside text search, outlines and image-only behaviour on the Jolla. |
| #139 | Verify | Local destinations, jump-back and explicit external confirmation are wired. Check rotated destinations and editor taps on the Jolla. |
| #140 | Partial | Field list, previous/next, next missing required field, focus outline and reset are wired. Invalid-value markers and rotated-field tests remain. |
| #141 | Verify | Optional aspect locking applies the SDK resize modifier without changing move gestures. Test the handles across rotation, zoom and frozen panes on the Jolla. |
| #142 | Partial | Source zoom, wrap, selection and undo work. Guides, whitespace rendering, bracket matching and shortcut coverage remain. |
| #143 | Partial | Registry generates routing fixtures. Rich office fixtures exist. Full operation and independent-reader results for all entries remain. |
| #146 | Verify | Dependency pins, release asset checks and published source matching are scripted. Build the ARM64 RPM and test Harpoon upgrade. |
| #148 | Partial | Recovery fixture covers checkpoint failure, missing originals and redirected paths. Add full disk, interrupted-write and converter fault tests. |
| #152 | Verify | DOCX and ODT create/edit/save and rich fixtures exist. Independent layout fidelity tests are pending on the built RPM. |
| #153 | Verify | RTF create, save and basic formatting are wired. Run the installed round trip and check formatting. |
| #154 | Verify | Legacy DOC imports and edits as a DOCX copy. Check rich DOC source preservation and target output. |
| #161 | Verify | XLSX and ODS create/edit/save and rich fixtures exist. Check workbook contents, structure and formatting independently. |
| #162 | Verify | XLS save checks data and number-formats after reconversion. Build and verify successful and refused conversions on the phone. |
| #163 | Verify | Delimited dialect and encoding regressions pass. Exercise save/reopen from the app. |
| #184 | Verify | TXT aliases and codec fixtures pass. Check BOM and line endings after on-device edits. |
| #185 | Verify | Markdown code and offline formatted preview are present. Check output in a second reader and on the phone. |
| #187 | Verify | Source extension and structural-diagnostic fixtures pass. Exercise supported formats with the Jolla keyboard. |
| #188 | Verify | Source codecs and strict JSON, YAML, TOML, XML and configuration fixtures pass. Exercise files in the installed app. |
| #190 | Verify | The registry covers every listed suffix and the host exercises routing and text byte round trips. Adds shared C-family and patch highlighting. Try each native entry point on the phone. |
| #191 | Verify | Native filename and shebang detection covers common text files, including extensionless Unicode. Extensionless save works and mixed line endings are preserved on matched lines. Host fixtures cover detection and encoding. |

## 0.2.6 review

Reviewed all 25 feasible P0 and 47 feasible P1 targets against the source. **Verify** means the main implementation is present and the listed acceptance checks remain. **Partial** means a code or verification gap is listed. **Missing** means the requested workflow is still open. ARM64 build, Harpoon upgrade and Jolla acceptance results are pending.

- **0.2.6** adds draft recovery, presentation authoring, PDF reading and markup tools, document layout controls and worksheet tab management.
- **0.2.5** brought reading mode into the viewer and options, grouped file creation, and extended word, sheet and source controls.
- **0.2.4** expanded entry points, delimited import, protected documents, presentation viewing and format fixtures.

| Target | 0.2.6 | Evidence and remaining work |
| --- | --- | --- |
| #001 | Verify | Shared registry, desktop MIME check and 93 host routes pass. Exercise installed picker and chooser. |
| #002 | Verify | Fixture checks cover upper-case names, mismatches and ZIP/compound routing. Check manual text and unknown-file flows on the Jolla. |
| #003 | Verify | Grouped New file picker and confirmed duplicate replacement are wired. Reopen each created format on the phone. |
| #005 | Verify | PDF range, PNG, sharing and printing have entry points. Check visual range fidelity and a print target. |
| #006 | Verify | Password prompt and retry are wired. Run the SDK missing/wrong/right password matrix and check the existing file on the phone. |
| #007 | Verify | Tests cover decimal conversion, multiline records and truncated UTF-16 previews. Confirm the preview and actual import on the Jolla. |
| #009 | Verify | Atomic private checkpoints, restore, copy and discard. Host tests cover previous generation retention, path safety and a missing original. Kill and reopen each editor kind. |
| #010 | Partial | Fingerprint and destination checks cover normal saves, copies and draft saves. Exercise concurrent external writes, removable storage and converter failure. |
| #016 | Verify | All caps, small caps, case and character spacing are exposed. Check mixed formatting and same-format reopening. |
| #017 | Verify | Word uses the SDK format clipboard and a single undo action. Check fonts, alignment and list formatting on Jolla and reopen a saved DOCX. |
| #019 | Verify | Before/after spacing and indentation controls are wired. Verify hanging indents and precise units in DOCX and ODT. |
| #020 | Verify | Shading and direction controls are wired. Check mixed-direction selections and the caret with the Jolla keyboard. |
| #021 | Partial | Number and multilevel styles, restart at one and continue. Custom markers and an arbitrary starting number still need controls. |
| #022 | Verify | Paper settings, physical margins and orientation are exposed. Check multi-section output and preservation. |
| #023 | Partial | Column and section breaks and column count are wired. Odd/even breaks, column spacing and balancing remain. |
| #024 | Partial | Header/footer editing, first-page and odd/even options, and page number insertion are wired. Page count fields, positioning and numbering restart remain. |
| #025 | Partial | Insert, return to reference, numbering properties and conversion are wired. Direct next/previous note navigation and saved numbering tests remain. |
| #027 | Verify | Insert, change or remove web, email and bookmark links and insert common symbols. External destinations require confirmation. Check target and link text after saving. |
| #028 | Partial | Table dimensions and structure actions are available. An interactive size grid and style previews remain. |
| #029 | Partial | Selected and all-change actions and display modes are wired. Author filtering and its review UI remain. |
| #030 | Verify | Anchored comments, editing, replies, resolve/reopen and deletion are wired. Check ODT reopening and anchors in a second reader. |
| #039 | Partial | Range fill command is present. Touch fill, paste modes, transpose and area-aware multiline paste remain. |
| #040 | Partial | Alignment, rotation and named cell style selection are wired. Style previews and cross-format verification remain. |
| #041 | Verify | Merge checks warn about possible value loss and allow undo and unmerge. Check real ranges in XLSX and ODS. |
| #043 | Partial | Numeric sizing, hide/show, insert/delete and autofit are present. Drag sizing and independent width/height checks remain. |
| #044 | Verify | Named navigation, duplication, reorder, visibility and tab colour are wired. Worksheet views are retained during a session. Check active cell and viewport after reorder and reopening. |
| #061 | Verify | PPTX and ODP have slide metadata, thumbnails, zoom and swipe. Check native entry points and rotation on the Jolla. |
| #063 | Verify | Add, duplicate, move, hide/show, delete and undo are wired. Check active slide and hidden state in saved files. |
| #064 | Verify | Slide layouts and text boxes can be selected and edited. Check placeholder and keyboard focus on the phone. |
| #066 | Verify | Separate speaker-note editor and text export. Check note placement and text in an independent PPTX and ODP reader. |
| #076 | Verify | Highlight, underline, strikeout, colour and copy are wired. Check rotated and multiline selections in a second PDF reader. |
| #077 | Verify | Pen, stroke preview, width, colour, eraser and undo are connected. Check saved strokes and input latency on the Jolla. |
| #078 | Partial | Notes and free-text placement, editing, deletion and drawing handles are connected. A general annotation inspector and free-text styles remain. |
| #079 | Verify | Text widgets, list/dropdowns and native checkbox/radio interaction are connected. Check field values and appearance after reopening. |
| #080 | Verify | Draw, clear, place, move, resize and delete a visual signature. Check rotated pages and persistence in another reader. |
| #095 | Partial | Local picture insertion uses native orientation handling. Camera capture and supported image-format round trips remain. |
| #096 | Partial | Insert common shapes, lines, elbow connectors and text boxes. Connector attachment when moving endpoints and saved coordinates need verification. |
| #098 | Verify | Column, bar, line, scatter and pie chart controls include titles, workbook ranges and embedded tabular data. Check type support and round trips in each editor. |
| #108 | Verify | Source registry and 93 route fixtures pass. Check native opening and saving of each named source family. |
| #109 | Verify | Custom UTF-8 filenames and extension-based grammars are wired. An arbitrary suffix uses the in-app text route. Check the native chooser for registered types. |
| #112 | Partial | Find, case/whole-word, line jumps, replacement count and undo are present. Bounded regex is open. |
| #120 | Verify | Open and save errors distinguish common file and converter failures. Check permission and disk failures on the device. |
| #121 | Verify | Picker, recent items, native D-Bus Open and sharing use shared activation. Exercise concurrent file requests with pending edits on the device. |
| #123 | Partial | Per-file reader position, in-session sheet view and recent-item removal are wired. Persistent source caret and per-workbook active sheet remain. |
| #124 | Partial | Searchable common commands show applicable editors and disabled reasons. Move all specialist actions into the shared command catalogue. |
| #125 | Partial | Format, PDF, slide and workbook panels are contextual. Complete selection-aware actions and keyboard focus checks remain. |
| #128 | Verify | Reader controls, save/discard/cancel, Silica back and recovery pages are wired. Check overlays and IME transitions on the Jolla. |
| #132 | Verify | View-only find and Word reading reflow are wired. Check the logical reading anchor through layout changes and rotation. |
| #134 | Verify | Tap/range references and cross-sheet formula entry are wired. Check actual keyboard composition and commit/cancel. |
| #135 | Partial | Touch selection, headers and range addressing are present. Keyboard extension and merged/frozen hit testing need further work. |
| #136 | Partial | The engine-backed picker and inline formula suggestions are wired. Function categories, argument hints and actionable formula diagnostics remain. |
| #137 | Verify | Page jumps and mode anchor regressions pass on the host. Check reopening, zoom and editing transition in a long PDF. |
| #138 | Verify | Text-layer find, outlines and page thumbnails are wired. Check long-document latency and scanned pages. |
| #139 | Verify | Local destinations, jump-back and explicit external confirmation are wired. Check rotated destinations and editor taps on the Jolla. |
| #140 | Partial | Field list, previous/next, next missing required field, focus outline and reset are wired. Invalid-value markers and rotated-field tests remain. |
| #141 | Partial | Handles feed SDK move and resize. Aspect locking and verification at varied zoom, rotation and frozen panes remain. |
| #142 | Partial | Source zoom, wrap, selection and undo work. Guides, whitespace rendering, bracket matching and shortcut coverage remain. |
| #143 | Partial | Registry generates routing fixtures. Rich office fixtures exist. Full operation and independent-reader results for all entries remain. |
| #146 | Verify | Dependency pins, release asset checks and published source matching are scripted. Build the ARM64 RPM and test Harpoon upgrade. |
| #148 | Partial | Recovery fixture covers checkpoint failure, missing originals and redirected paths. Add full disk, interrupted-write and converter fault tests. |
| #152 | Verify | DOCX and ODT create/edit/save and rich fixtures exist. Independent layout fidelity tests are pending on the built RPM. |
| #153 | Verify | RTF create, save and basic formatting are wired. Run the installed round trip and check formatting. |
| #154 | Verify | Legacy DOC imports and edits as a DOCX copy. Check rich DOC source preservation and target output. |
| #161 | Verify | XLSX and ODS create/edit/save and rich fixtures exist. Check workbook contents, structure and formatting independently. |
| #162 | Verify | XLS save checks data and number-formats after reconversion. Build and verify successful and refused conversions on the phone. |
| #163 | Verify | Delimited dialect and encoding regressions pass. Exercise save/reopen from the app. |
| #184 | Verify | TXT aliases and codec fixtures pass. Check BOM and line endings after on-device edits. |
| #185 | Verify | Markdown code and offline formatted preview are present. Check output in a second reader and on the phone. |
| #187 | Verify | Source extension and structural-diagnostic fixtures pass. Exercise supported formats with the Jolla keyboard. |
| #188 | Verify | Source codecs and strict JSON, YAML, TOML, XML and configuration fixtures pass. Exercise files in the installed app. |
| #190 | Partial | Several source families have routes. Confirm all listed suffixes and fill gaps for current grammar and MIME coverage. |
| #191 | Partial | Custom filenames and explicit Open as text work. Automatic recognition of the full filename and shebang list remains. |

## Milestones

| Milestone | Target | Exit test |
| --- | --- | --- |
| M1 · File coverage | Central format registry, blank files, core Save As, PPTX/ODP viewer, source files, import controls and loss warnings | Open through the picker, recent files and Sailfish file manager. Create, edit, save and reopen the core document, workbook, text and tabular types. Render PPTX and ODP slides on the Jolla. |
| M2 · Core editing | Presentation authoring, document layout and references, spreadsheet formatting and data tools, PDF forms and ink, reliable recovery | Pass editable PPTX and ODP round-trips, multi-sheet XLSX and ODS tests, structured DOCX and ODT tests, and fill/sign/save a PDF in a second reader. |
| M3 · Advanced workflows | Advanced spreadsheet analysis, objects and charts, presentation design, PDF page tools and wider import/export | Verify complex fixtures in independent applications, including charts, pivots, speaker notes, links and rotated PDF forms. |
| M4 · Specialist coverage | Diagrams, archival and publishing formats, print fidelity, OCR, specialist data and extended editor tools | Establish converter capability and a per-format test suite before enabling or advertising each workflow. |

**Status values.** **Missing** means there is no user-facing implementation in the reviewed baseline. **Partial** means the baseline implements a subset. **Verify** means the target needs a fixture or a device test before support can be claimed. **Probe** in the compatibility matrix means a converter, codec or renderer must first demonstrate the capability in the pinned Sailfish build. Proposed features and milestone assignments are planning decisions.

**Baseline.** OfficeFish already exposes DOCX, ODT, RTF, DOC, XLSX, ODS, XLS, CSV, PDF and TXT. DOC edits save as a DOCX copy. The PDF editor has notes, yellow highlighting and conversion of eligible pages. PY, TEX, MD and MARKDOWN use the source editor. Search/replace, formula insertion, sheet management, touch selection, recent files, same-format copies, sharing and printing already have entry points. [Baseline README](https://github.com/newuser124531/officefish/blob/59b41ee/README.md#open-and-edit) · [Routing and save code](https://github.com/newuser124531/officefish/blob/59b41ee/src/documentworker.cpp)

**Priority.** P0 covers the file-coverage milestone (M1), P1 covers core editing (M2), P2 covers advanced workflows (M3), and P3 covers specialist coverage (M4). A format with separate viewing and editing milestones is sorted by its first deliverable. Within a stream, targets with equal priority follow their existing tracker order.

**Feasibility.** **Feasible** means the scoped target has an identified implementation route in OfficeFish, Qt/Sailfish or supported upstream code. **Conditional** means a dependency, binding, performance test or interoperability check must succeed before the full target is viable. **Not feasible** means the stated route cannot work within the local, offline scope. A row can have feasible partial support and still be conditional for its complete target. These are engineering assessments. Release and device status remains in the baseline and acceptance columns.

**Numbering.** Each feature and format group has a stable number. New entries are numbered in order of addition and filed under the relevant stream and priority.

| Stream type | Targets | Feasible | Conditional | Not feasible |
| --- | --- | --- | --- | --- |
| Functional features | 119 | 56 | 63 | 0 |
| UI and UX improvements | 24 | 21 | 3 | 0 |
| Verification and release | 12 | 5 | 7 | 0 |
| File-format groups | 47 | 12 | 34 | 1 |
| Total | 202 | 94 | 107 | 1 |

## Functional features

### File handling and recovery

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 001 | FILE-01 | P0 | M1 | Partial | Central format and capability registry | **Feasible.** The current extension set and desktop entries can use a shared registry. Generate or check MIME mappings against that registry during packaging. | Picker, Sailfish MIME registration, activation, recent files, New and Save As agree on view/edit/create/save capabilities. |
| 002 | FILE-02 | P0 | M1 | Missing | File detection and routing | **Feasible.** Qt MIME detection and bounded inspection of container manifests cover common routing cases. An explicit format choice can resolve genuinely ambiguous inputs. | Handle uppercase extensions, mislabelled files, ZIP-based office formats, binary lookalikes and ambiguous XML. Allow an explicit Open as Text choice for decodable text. |
| 003 | FILE-03 | P0 | M1 | Missing | New file and destination picker | **Feasible.** The worker can open local blank templates and create text files directly. Bundle verified templates and use the registered save path to create the requested type. | Create DOCX, ODT, RTF, XLSX, ODS, CSV, TSV, TXT, MD and custom source files in a chosen writable folder. Ask before replacing a duplicate. Open the new file in the editor so the user can paste immediately. |
| 004 | FILE-05 | P0 | M1 | Partial | Save As and copy workflows | **Conditional.** Destination picking and staged copies build on the current save path. Cross-format export requires explicit converter pairs and loss checks. | Pick name, folder and output format. Preserving unsaved edits after a copy, cancelling, and conflicts with existing files all have tests. |
| 005 | FILE-06 | P0 | M1 | Partial | First-class PDF and image export | **Feasible.** The print path already creates a PDF and the renderer produces images. Expose those outputs directly and validate presentation page-range rendering when the slide viewer lands. | Write an actual PDF beside the chosen output, share the generated file, and support selected pages/slides where available. With copied email text in a new ODT, print the current edits as a PDF through SeaPrint and reopen the saved ODT. |
| 006 | FILE-08 | P0 | M1 | Partial | Protected document opening | **Feasible.** The engine has password-aware opening and upstream tests for protected files. Add a prompt and retry flow for the verified combinations. | Prompt for valid passwords for supported Word, spreadsheet, presentation and PDF samples. Preserve the file and recover safely after a wrong password. |
| 007 | FILE-13 | P0 | M1 | Partial | Delimited import settings | **Feasible.** The pinned engine accepts text import options. The preview can use a bounded, quote-aware parser and pass the chosen dialect downstream. | Preview encoding, delimiter, quoted fields, decimal conventions and row/column counts before accepting an import. |
| 008 | FILE-04 | P1 | M2 | Missing | New presentation and reusable templates | **Conditional.** The presentation SDK ships with the app, but these templates need a native slide session and proven PPTX and ODP output. | Create PPTX and ODP. Instantiate DOCX/XLSX/PPTX and ODF template families without modifying the template file. |
| 009 | FILE-10 | P1 | M2 | Missing | Recover unsaved edits | **Feasible.** OfficeFish already stages saves, and FjordOffice demonstrates recovery on Sailfish. Use separate atomic recovery copies and protect access to any decrypted work. | Recover after a crash or kill, identify the unsaved copy, and offer restore, save copy or discard. Exercise word, sheet, slide, PDF and source editors. |
| 010 | FILE-11 | P1 | M2 | Partial | External-change and overwrite safety | **Feasible.** The existing original fingerprint and atomic write are practical building blocks. Add conflict checks to every route that replaces a user file. | Retain the current original-fingerprint check. Test conflicts in recovery, export, same-name copies, symlink or removable-storage changes and conversion failures. |
| 011 | FILE-14 | P1 | M2 | Missing | Fidelity and conversion report | **Conditional.** Known limitations can be reported now. A reliable feature-by-feature loss estimate needs a source/output inventory and evidence from representative conversions. | Show concrete losses such as macros, charts, notes, formatting or formulas before the user chooses the output. Report unsupported features after import. |
| 012 | FILE-15 | P1 | M2 | Missing | Cancel and retry long operations | **Conditional.** Queued and chunked work can be cancelled in the app. Prompt cancellation inside a blocking native converter needs its own process or engine interrupt support. | Cancel large opens, imports and exports. Keep the prior file or unsaved session usable and remove abandoned temporary output. |
| 013 | FILE-09 | P2 | M3 | Missing | Document password management | **Conditional.** Engine password operations exist for selected Office formats. Require independent reopen and preservation checks for every writable type before exposing the action. | Set/change/remove passwords through established library APIs for verified formats. Reopen protected output independently and test recovery retention. |
| 014 | FILE-16 | P2 | M3 | Missing | Document properties and export hygiene | **Conditional.** Metadata APIs differ by format. Start with verified fields and inspect published copies for leftover comments, thumbnails and document properties. | Inspect and edit supported title/author/subject metadata. Offer a cleaned sharing copy with explicit review of comments and metadata. |
| 015 | UX-11 | P2 | M3 | Missing | Local batch conversion | **Conditional.** Verified per-file converters can run sequentially in a local queue. A dependable cancel/overwrite flow requires isolated jobs and predictable output names. | Let the user select files and destinations, preview losses and collisions, see progress, cancel safely and inspect per-file results. |

### Text documents

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 016 | DOC-01 | P1 | M2 | Partial | Character formatting | **Feasible.** Euro-Office already exposes several advanced character properties. Wire the verified capabilities and test combined formatting over mixed selections. | Add all caps, small caps, change case, character spacing, and advanced type effects supported by the engine. Existing bold, italic, baseline and underline survive combined edits. |
| 017 | DOC-02 | P1 | M2 | Missing | Format painter | **Feasible.** FjordOffice demonstrates format copying and application. The same selection-state pattern fits the OfficeFish word editor. | Copy character/paragraph formatting and apply it to a new selection. Fonts, list and alignment settings apply without changing text. |
| 018 | DOC-03 | P1 | M2 | Partial | Style management | **Conditional.** Applying named styles already has an entry point. Updating style definitions and rendering independent previews require more engine bindings and round-trip tests. | Preview paragraph and character styles, apply or update a style from selection, restore defaults and preserve named styles on save. |
| 019 | DOC-04 | P1 | M2 | Partial | Paragraph spacing and indentation | **Feasible.** The pinned bridge has paragraph-spacing and first-line-indent operations. The work is primarily controls, units and selection-state mapping. | Add paragraph spacing before/after, first-line and hanging indents, precise line spacing, and left/right measurements alongside existing presets. |
| 020 | DOC-05 | P1 | M2 | Missing | Paragraph decoration and direction | **Feasible.** Paragraph shading and reading direction are supported by the upstream editing toolchain. Verify mixed-direction selection and caret handling on Qt 5.6. | Set background shading and paragraph direction. Test mixed LTR/RTL text, including caret movement and text selection. |
| 021 | DOC-06 | P1 | M2 | Partial | Lists and numbering | **Feasible.** The existing list action can be extended with supported list presets and numbering operations. Add fixtures for nested levels and continuation. | Add multilevel styles, list level controls, custom markers, numbered restart, continue from prior list and start-at value. |
| 022 | DOC-08 | P1 | M2 | Missing | Page setup | **Feasible.** FjordOffice already exposes size, orientation and margins. OfficeFish can map the existing engine operations to native controls. | Change paper size, custom dimensions, orientation, margin presets and section settings. Verify A4, Letter, landscape and mixed-section documents. |
| 023 | DOC-09 | P1 | M2 | Partial | Breaks and columns | **Feasible.** The existing break command can be extended using upstream break and column settings. Test multi-section layout after saving. | Add column breaks, continuous and odd/even section breaks, and configurable column count, spacing and balancing. Test existing page/line breaks. |
| 024 | DOC-10 | P1 | M2 | Missing | Headers, footers and page fields | **Feasible.** The pinned engine exposes header/footer editing and options. Add a visible editing mode and test page fields across sections. | Edit per section, first-page and odd/even variants. Set page numbering, restart, page count, and header/footer positioning. |
| 025 | DOC-12 | P1 | M2 | Missing | Footnotes and endnotes | **Feasible.** The engine exposes notes and numbering settings. Add navigation and verify note identifiers and displayed numbering on reopen. | Insert, jump to/from the reference, edit numbering and restart rules. Convert between note types as a separate reversible action. |
| 026 | DOC-13 | P1 | M2 | Partial | Contents and cross-references | **Conditional.** Heading navigation is already present and inserting a TOC is supported. Cross-references, captions and named bookmarks need separate integration and fidelity checks. | Keep heading navigation. Insert/update a real TOC, follow its links, and add bookmarks, cross-references and captions. |
| 027 | DOC-14 | P1 | M2 | Missing | Links and symbols | **Feasible.** FjordOffice and the upstream mobile editor provide working command patterns. Use the existing Sailfish URL handler with explicit destination confirmation. | Insert/edit/remove web, mail and internal links and pick symbols. Opening an external link shows its target and requires a deliberate action. |
| 028 | DOC-15 | P1 | M2 | Partial | Table authoring | **Feasible.** The existing table operations and upstream style metadata are sufficient for a richer table UI. Keep style thumbnails and structural edits independently testable. | Add size grid, preview styles, select/delete whole table, and preserve existing row/column and merge/split actions. |
| 029 | DOC-19 | P1 | M2 | Partial | Track changes and review | **Feasible.** OfficeFish can already accept or reject a single change and upstream exposes review modes. Expand the commands and preserve changes when switching modes. | Add accept/reject all, author/filter controls and original/final/markup modes. Keep existing single-change actions. |
| 030 | DOC-20 | P1 | M2 | Missing | Local document comments | **Feasible.** The pinned bridge exposes local comment threads and upstream reopen tests. Add notes UI and verify comments remain anchored after edits. | Anchor, edit, reply, resolve/reopen and delete threads. Preserve comment positions and IDs across save and reopening in another editor. |
| 031 | DOC-07 | P2 | M3 | Missing | Paragraph flow and tabs | **Conditional.** Several flow rules exist in the bridge. Full tab stop, leader and border editing needs additional bindings and per-format preservation tests. | Add keep-with-next, keep-lines-together, widow/orphan control, page-break-before, tab stops, leaders and paragraph borders. |
| 032 | DOC-11 | P2 | M3 | Missing | Backgrounds and watermarks | **Conditional.** Watermarks have an upstream implementation. Page backgrounds and borders need a separately verified path for DOCX and ODT. | Add text/image watermarks, page background and page borders. Changes survive export and independent reopen. |
| 033 | DOC-16 | P2 | M3 | Missing | Advanced table layout | **Conditional.** Basic dimensions and shading are practical. Header repetition, table formulas and sorting need additional APIs and Word/ODF verification. | Add dimensions, autofit, cell margins, alignment, repeating headers, shading/borders, and formulas or sorting where supported. |
| 034 | DOC-18 | P2 | M3 | Missing | Local spell-check and language | **Conditional.** The engine has spelling integration and the app can work offline. Package dictionaries and verify licence, supported language codes and device resource use. | Select document/selection language, enable local dictionaries, offer replacement/ignore/add actions and mark misspellings while typing. |
| 035 | DOC-21 | P2 | M3 | Missing | Structured Word content | **Conditional.** The upstream desktop editor supports several structured objects. Native editing and preservation of unknown controls need separate round-trip validation. | Add supported fields, content controls, reusable building blocks and document properties. Preserve unknown controls in unchanged content. |
| 036 | DOC-22 | P3 | M4 | Missing | Document comparison and mail merge | **Conditional.** Local comparison and mail merge are implementable with additional document APIs or a local pipeline. Existing OfficeFish bindings provide neither complete workflow. | Compare two local files into tracked changes and merge a local table into separate output documents with record preview. |
| 037 | DOC-24 | P3 | M4 | Missing | Publishing proofing controls | **Conditional.** Dictionary hyphenation and visible formatting marks are plausible engine additions. Accessible authoring checks need format-aware inspection and a defined rule set. | Add hyphenation, nonprinting characters, section-level layout guides and accessibility checks where supported by the underlying editor. |

### Spreadsheets

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 038 | SHEET-05 | P1 | M2 | Verify | Formula compatibility | **Conditional.** A representative formula suite can establish compatibility for individual functions. Universal equivalence across Excel/ODF functions and engines is outside the tested stack. | Verify supported arrays, dynamic spills, lookup, statistical, financial, date, locale and cross-sheet formulas through XLSX/ODS reopen. Preserve unsupported cached values and report errors. |
| 039 | SHEET-06 | P1 | M2 | Partial | Copy, paste and fill | **Feasible.** Worksheet selection and fill are already implemented. Add structured clipboard modes and a fill gesture over the established sheet commands. | Add a drag fill handle, values/formulas/formats paste choices, transpose and area-aware paste from multiline clipboard data. Preserve numeric types and blanks. |
| 040 | SHEET-07 | P1 | M2 | Partial | Cell alignment and formatting | **Feasible.** The pinned bridge already exposes cell styles, alignment and rotation. Use guarded selection state and quantify supported format differences. | Add horizontal/vertical alignment, rotation/orientation, bidirectional text and cell style previews. Keep existing fonts, fills, decimal controls, wrap and borders. |
| 041 | SHEET-08 | P1 | M2 | Missing | Merge and unmerge spreadsheet cells | **Feasible.** The bridge has a merge command. Add loss warnings, exact undo and coverage for mixed or already-merged selections. | Validate the selection, warn if values would be lost, undo cleanly and reopen merged rectangles correctly. |
| 042 | SHEET-09 | P1 | M2 | Partial | Number and date formats | **Conditional.** Existing number formats can be expanded immediately. Custom format strings and locale semantics require save/reopen checks in each target format. | Add thousands grouping, date patterns, scientific, fractions, account formats and custom formats. Keep the underlying value and locale on round-trip. |
| 043 | SHEET-10 | P1 | M2 | Partial | Row and column controls | **Feasible.** Engine operations for width, height and hide/show are available. Add gestures and numeric controls without affecting adjacent selections. | Resize to a numeric value or by dragging, hide/unhide, autofit, insert on either side, and preserve dimensions when exporting. |
| 044 | SHEET-11 | P1 | M2 | Partial | Worksheet management | **Feasible.** Move, hide and show APIs extend existing add, rename and delete. Verify active-tab identity and selection across structural changes. | Add duplicate, reorder, hide/unhide, tab colour and navigation by name. Retain active sheet, scroll position and current cell. |
| 045 | SHEET-12 | P1 | M2 | Partial | Freeze and split panes | **Conditional.** Explicit row/column freeze controls can use the current bridge. Independently scrolling split panes need renderer and interaction support. | Keep existing freeze/unfreeze. Add explicit top row/first column settings and probe independent split panes. Verify scrolled and zoomed hit testing. |
| 046 | SHEET-13 | P1 | M2 | Missing | Sorting and filtering | **Conditional.** The web/SDK editor has sorting and filters. Expose native bindings and verify criteria and table ranges survive saving and reopening. | Sort selected data with headers, multi-key order and stable row integrity. Add autofilters by value, text, number, date or colour where supported. |
| 047 | SHEET-14 | P1 | M2 | Missing | Structured tables | **Conditional.** Structured tables are represented in the underlying editor. A native UI needs table and formula bindings plus XLSX/ODS fidelity checks. | Create, name, resize and style tables with header/total rows, banding, calculated columns and structured references. |
| 048 | SHEET-04 | P2 | M3 | Missing | Formula tools | **Conditional.** Reference toggles and names can use the existing formula and range representations. Dependency tracing and calculation controls need extra engine hooks. | Add argument wizard, relative/absolute reference cycling, names, calculation mode and inspection of precedents/dependents where supported. |
| 049 | SHEET-15 | P2 | M3 | Missing | Conditional formatting | **Conditional.** The upstream spreadsheet editor implements conditional formatting. Native rule management and format-specific persistence need adapters and fixtures. | Create and manage value/formula rules, duplicate flags, colour scales, data bars and icons. Test precedence and saved rendering. |
| 050 | SHEET-16 | P2 | M3 | Missing | Data validation | **Conditional.** Existing upstream validation features provide a starting point. Drop-down interaction, rule encoding and error behaviour need native bindings and fixtures. | Add dropdown lists, number/date/text rules, custom constraints, prompts, error actions and a clear-rule operation. |
| 051 | SHEET-17 | P2 | M3 | Missing | Named ranges | **Conditional.** Named ranges exist upstream. Expose workbook and sheet scopes, and verify formula and rename semantics in the native build. | Create/edit/delete local and workbook names, navigate to names and preserve references on rename. |
| 052 | SHEET-18 | P2 | M3 | Missing | Data preparation | **Conditional.** The upstream web app provides several data tools. Implement each through proven SDK actions, with previews and single-step undo. | Text to columns, remove duplicates, grouping/outlining and subtotals. Preview affected columns and preserve original data until commit. |
| 053 | SHEET-19 | P2 | M3 | Missing | Pivot tables | **Conditional.** Pivot model support exists in the web editor. Native creation, refresh and field settings need sizeable integration and schema round-trip checks. | Create and refresh from a range or table, configure rows/columns/values/filters, change aggregation and verify recalculation after an edit. |
| 054 | SHEET-20 | P2 | M3 | Missing | Slicers and advanced grouping | **Conditional.** Slicers depend on working native table/pivot bindings. Cross-format retention and metadata require separate acceptance tests. | Add interactive filters tied to verified table/pivot sources. Save/reopen filters and grouping without changing source values. |
| 055 | SHEET-21 | P2 | M3 | Missing | Workbook and sheet protection | **Conditional.** Protection operations exist upstream. Document each supported behaviour and verify it after save rather than relying on UI restrictions alone. | Control permitted edits on sheets, protected ranges and workbook structure. Verify state and edit limits after reopening. |
| 056 | SHEET-22 | P2 | M3 | Missing | Notes and threaded cell comments | **Feasible.** The pinned bridge handles sheet comments and has reopen tests. Support threads first, then verify anchor behaviour after sorting and inserts. | Create, jump, edit, resolve and delete comments. Confirm anchors survive sorting and row insertion. |
| 057 | SHEET-23 | P2 | M3 | Partial | Worksheet printing and export | **Feasible.** OfficeFish already exports for print and the engine exposes sheet-print setup. Surface print areas, scaling and titles that survive the export path. | Select sheets or print area, orientation, margins, repeated titles, page breaks and scale. Compare preview with the saved PDF. |
| 058 | SHEET-25 | P2 | M3 | Missing | Spreadsheet chart and drawing tools | **Feasible.** The pinned bridge includes sheet drawings, charts and range assignment. Native selection is the main work, with anchor retention checked per format. | Add images, charts, shapes and hyperlinks from worksheet view. Keep drawing anchors and chart data ranges stable during row/column changes. |
| 059 | SHEET-26 | P2 | M3 | Verify | Workbook interoperability | **Feasible.** The test suite can run fixture comparisons without a new engine. Record per-format incompatibilities and gate claims on independent reopen. | Reopen edited XLSX/ODS/XLS in independent readers. Check charts, formulas, conditional rules, hidden/frozen state, dates and long numeric identifiers. |
| 060 | SHEET-24 | P3 | M4 | Missing | What-if analysis | **Conditional.** Goal Seek and Solver have upstream surfaces. Bringing them to Sailfish requires verified backed calculations, local resource budgets and an undoable result flow. | Add Goal Seek and probe Solver settings for objective, changing cells and constraints. Use deterministic local fixtures and undo applied results. |

### Presentations

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 061 | SLIDE-01 | P0 | M1 | Missing | Presentation viewer | **Feasible.** The slide SDK is bundled and FjordOffice already demonstrates viewing. Add the format route, slide page model and a tested thumbnail cache. | Open PPTX and ODP through all entry points. Swipe slides, select thumbnails, zoom, fit and rotate the phone without losing position. |
| 062 | SLIDE-02 | P1 | M2 | Missing | Create, edit and save decks | **Conditional.** The upstream engine has a presentation session and editing APIs. OfficeFish needs its own route, templates, drawing selection and verified PPTX/ODP output. | Start from a blank PPTX/ODP and edit or save a copy of an existing deck. Preserve slide order, text and figures in two readers. |
| 063 | SLIDE-03 | P1 | M2 | Missing | Slide management | **Feasible.** The pinned bridge exposes duplicate, move, hide and delete. Add slide state and undo once the presentation session supports edits. | Add, duplicate, reorder, hide, unhide and delete slides with undo. Hidden slides remain editable. |
| 064 | SLIDE-04 | P1 | M2 | Missing | Slide layout and placeholders | **Feasible.** Upstream has layout selection and text-box editing. Verify placeholders and input focus in the native slide editor. | Choose layouts, edit placeholders, add or format text boxes, and retain correct insertion and selection on small screens. |
| 065 | SLIDE-05 | P1 | M2 | Missing | Insert content | **Conditional.** Tables, shapes, images and charts use separate supported APIs. Keep SmartArt and converted format retention conditional on object fidelity tests. | Add tables, pictures, shapes, charts, SmartArt and links. Place/resize using touch and snap without scrolling the slide. |
| 066 | SLIDE-09 | P1 | M2 | Missing | Speaker notes | **Feasible.** The bridge supports speaker note text. Expose note editing separately and verify independent readers retain it. | View and edit notes separately from slide content, preserve them on save and offer notes-aware export. |
| 067 | SLIDE-06 | P2 | M3 | Missing | Themes and colour schemes | **Feasible.** The bridge supports themes and colour schemes. Add bounded previews and check theme-linked properties across multiple slides. | Show theme previews, apply to selected or all slides, and keep theme-dependent styles linked correctly. |
| 068 | SLIDE-07 | P2 | M3 | Missing | Slide size and background | **Feasible.** The bridge exposes slide size, fill and background operations. Test how existing objects scale when size or aspect ratio changes. | Support standard, widescreen, custom canvas and coloured, gradient or image backgrounds. Test scales and exports. |
| 069 | SLIDE-08 | P2 | M3 | Missing | Master layouts and slide fields | **Conditional.** Masters can be inspected through upstream layout state. Reliable master authoring and slide/notes fields need additional integration and persistence tests. | View masters and probe editing master elements, slide numbering and slide/notes headers or footers. |
| 070 | SLIDE-10 | P2 | M3 | Missing | Transitions and timing | **Conditional.** The upstream engine has timing and transition metadata. Preview parity and cross-format effect preservation need individual tests. | Set effects, duration and manual/timed advance, preview changes and apply to one or all slides. |
| 071 | SLIDE-11 | P2 | M3 | Missing | Slideshow and presenter controls | **Feasible.** A native fullscreen viewer and local notes can build on slide rendering. Test timers, hidden slides, and resume after orientation changes. | Enter/exit fullscreen, skip hidden slides, navigate live and show notes or elapsed time where practical. |
| 072 | SLIDE-13 | P2 | M3 | Missing | Slide comments and search | **Feasible.** Search and local comment operations exist in the editing bridge. Connect the results to slide-specific navigation and independently reopen. | Add anchored slide comments, search/replace text and jump to a result on its slide. |
| 073 | SLIDE-14 | P2 | M3 | Missing | Handouts and export | **Conditional.** Printing and image rendering provide basic exports. Handout layout and options for speaker notes require dedicated layout work and tests. | Export slides or ranges to PDF, PNG/JPEG and handouts, with clear options for notes, hidden slides and aspect ratio. |
| 074 | SLIDE-15 | P2 | M3 | Verify | PPTX and ODP fidelity | **Feasible.** Comparison of the available features is practical with fixtures. Unsupported elements remain documented and preservation is tested individually. | Compare fonts, charts, animations, notes, masters and imported images. Label unsupported elements and keep them intact where possible. |
| 075 | SLIDE-12 | P3 | M4 | Missing | Animations and media | **Conditional.** Complex animations and media depend on SDK APIs and available codecs. Scope preview and authoring to effects and containers that pass offline tests. | Preview common animation and embedded media types offline. Probe authoring and verify preservation for unsupported actions. |

### PDF

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 076 | PDF-04 | P1 | M2 | Partial | Text selection and markup | **Feasible.** The PDF marking API already handles highlights and the upstream editor exposes underline and strikeout. Map coordinates once and verify rotated pages. | Keep yellow highlight. Add colour selection, underline, strikeout and copy. Verify endpoints, multi-line spans and rotated page coordinates. |
| 077 | PDF-05 | P1 | M2 | Missing | Freehand ink and eraser | **Feasible.** The upstream PDF bridge supports ink and erasing and FjordOffice exposes both. Add touch input and independent-reader round trips for stroke persistence. | Draw with visible feedback, change colour and width, erase, and undo/redo. Verify saved strokes in a second reader. |
| 078 | PDF-06 | P1 | M2 | Partial | Notes and free-text annotations | **Feasible.** Notes already work and the bridge exposes free-text annotations. Extend the selection and inspector UI and confirm that edits affect the correct annotation. | Add movable free-text boxes, text styling, note anchors and a general annotation selector. Edit/delete supported annotations and offer undo. |
| 079 | PDF-08 | P1 | M2 | Missing | Fill standard PDF forms | **Feasible.** FjordOffice fills standard fields and the pinned engine has form tests. Wire a dedicated form interaction path and verify saved values and appearances. | Type into text fields, toggle checkboxes/radio buttons, select list/dropdown choices and retain field data, appearance and tab order after saving. |
| 080 | PDF-11 | P1 | M2 | Missing | Drawn signature placement | **Feasible.** FjordOffice demonstrates a signature canvas and image placement. The native app can import the drawing locally and preserve it as a positioned image. | Finger/stylus signature pad with clear, preview and local placement. Move, resize, delete and independently reopen the result. |
| 081 | PDF-07 | P2 | M3 | Missing | Annotation catalogue and review | **Conditional.** The engine can expose annotation objects, but stamps, callouts and threaded review need subtype support and preservation tests in multiple readers. | Add stamps, shapes and callouts, reviewer filters, inline replies and exportable annotation summaries where supported. |
| 082 | PDF-10 | P2 | M3 | Missing | Richer form widgets | **Conditional.** Optional widget types vary by engine and file. Enable only tested date, image and multi-select fields, and report unsupported dynamic actions. | Support verified date, picture and multi-select fields. Probe external or dynamic forms and provide clear feedback for unsupported actions. |
| 083 | PDF-13 | P2 | M3 | Partial | Edit existing page content | **Conditional.** The current bridge can convert eligible pages. Accurate editing of arbitrary existing page content is limited by fonts, scanning and how the page represents objects. | Keep eligible-page conversion. Add selection, formatting and layout tools for text, shapes and images. Report conversion risks before changing a page. |
| 084 | PDF-14 | P2 | M3 | Missing | Page organisation | **Conditional.** The upstream PDF editing bridge has some page operations. Reorder, crop and undo require verification of page IDs, forms, annotations and destinations. | Thumbnail selection, reorder, insert blank/image/PDF pages, duplicate, delete, rotate and crop; update page references and undo across multiple pages. |
| 085 | PDF-15 | P2 | M3 | Missing | Merge, split and extract | **Conditional.** A suitable local PDF library can assemble or extract pages. Preserving forms, bookmarks and duplicate field names requires deliberate handling and cross-reader tests. | Combine or extract selected pages, preserve originals, and verify output page order, rotations, forms, outlines and destination handling. |
| 086 | PDF-16 | P2 | M3 | Missing | Create fillable PDFs | **Conditional.** SDK form authoring support exists upstream. The native editor needs field design bindings and independent validation of generated AcroForms. | Insert, name, align, configure and remove fields. Set required state, defaults and tab order, then validate with a second reader. |
| 087 | PDF-18 | P2 | M3 | Missing | Encrypted PDF workflows | **Conditional.** Password-aware open is practicable. Keeping protection through annotation save and recovery depends on the output path and must be checked in another reader. | Open supported protected PDFs and verify protection stays intact after annotate, save and recovery operations, or make the output change explicit. |
| 088 | PDF-19 | P2 | M3 | Missing | Scans and searchable PDF | **Conditional.** Image rendering is available, but searchable output needs an offline OCR engine, installed language data, text placement and Jolla performance tests. | Render scans reliably. Run optional offline OCR with language selection, review uncertain text and save a searchable copy with the original page imagery. |
| 089 | PDF-21 | P2 | M3 | Missing | Images to PDF and export | **Feasible.** Existing image and PDF rendering can handle page exports and image-to-PDF assembly. Verify size, orientation and output quality with local fixtures. | Combine selected images into a PDF, set page size/orientation and image quality, and export pages to images with explicit resolution settings. |
| 090 | PDF-23 | P2 | M3 | Verify | Compatibility regression suite | **Feasible.** Independent readers and non-sensitive fixtures can verify the exposed workflows. The result remains per feature and per format version. | Check signatures, pen, comments, forms, page rotation, crop, links, fonts and recovery in at least two readers. Include long, scanned, protected and malformed fixtures. |
| 091 | PDF-12 | P3 | M4 | Missing | Certificate-backed PDF signatures | **Conditional.** Certificate signing and validation are possible through an established PDF signing library. Sailfish certificate storage and interoperability need separate proof. | Use an established signing/validation library. Display signature validity and implications of editing existing signed PDFs, and verify in a second reader. |
| 092 | PDF-17 | P3 | M4 | Missing | Redaction | **Conditional.** An established redaction library can apply and verify a redacted copy. A visual cover alone cannot meet the acceptance test, so keep the action gated on actual content removal. | Apply real redactions to copied output, including underlying text/images and supported metadata. Verify that search, extraction and independent rendering expose no redacted content. |
| 093 | PDF-20 | P3 | M4 | Missing | Archival and accessibility exports | **Conditional.** Claimed PDF/A or accessibility conformance requires a suitable generator and independent validation. A basic PDF export provides neither guarantee. | Validate claimed PDF/A profiles, page labels, metadata and embedded fonts. Probe tagged/accessible PDF output and reading order checks. |
| 094 | PDF-22 | P3 | M4 | Missing | Embedded files and portfolios | **Conditional.** A PDF library must expose attachments and portfolio entries safely. Active actions stay disabled and extraction must respect local file permissions. | List and deliberately extract an attachment. Use standard local open permissions and safe filenames. Keep automatic actions disabled. |

### Objects and charts

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 095 | OBJ-01 | P1 | M2 | Missing | Import pictures and capture from camera | **Feasible.** FjordOffice demonstrates local image input and camera capture. Native permissions and supported codecs define the supported capture/import combinations. | Insert a local image or photo in word, sheet or slide editor with orientation and aspect ratio preserved. Request camera access only for capture. |
| 096 | OBJ-04 | P1 | M2 | Missing | Shapes, connectors and text boxes | **Feasible.** The bridge can insert shapes and editable labels. Connector attachment needs object-state mapping and a fixture that exercises movement and saving. | Insert shapes and editable labels, draw connectors, and preserve coordinates, connection points and text after moving objects. |
| 097 | OBJ-05 | P1 | M2 | Missing | Picture cropping and wrapping | **Conditional.** Text wrapping and basic image geometry have upstream examples. Crop and anchor retention must be checked across supported document and workbook types. | Crop and restore image size, change wrapping/anchoring and delete. Verify anchor positions and clipping after export. |
| 098 | OBJ-08 | P1 | M2 | Missing | Basic chart creation and editing | **Feasible.** The pinned engine supports chart insertion and type selection. Build a native picker and verify common chart types after reopening. | Create bar/line/scatter/pie charts, choose type, set data and labels, resize and save across word, sheet and slide where supported. |
| 099 | OBJ-03 | P2 | M3 | Missing | Geometry and arrangement | **Feasible.** Several geometry and arrange operations are present in the pinned drawing API. Add controls and verify supported rotation and grouping across editor types. | Position numerically, rotate, flip, align, distribute, change layer order, group/ungroup and duplicate with undo. |
| 100 | OBJ-06 | P2 | M3 | Missing | Fill, outline and effects | **Conditional.** The pinned bridge has several fill and outline controls. Gradients, images, opacity and theme linkage need per-editor support and fidelity checks. | Add solid/gradient/pattern/image fills, border dash/weight, opacity, shadows and theme-linked colours. Preserve supported presets. |
| 101 | OBJ-07 | P2 | M3 | Missing | SmartArt and diagrams in pages | **Conditional.** SmartArt insertion exists in the engine. Full editing and robust preservation of externally created diagrams need separate integration and fixtures. | Insert and edit supported SmartArt, update its text and styles, and preserve unsupported diagram structures on same-format save. |
| 102 | OBJ-09 | P2 | M3 | Missing | Chart range and data controls | **Feasible.** Chart range and data controls exist in the upstream bridge. Update only the intended data range and keep worksheet edits undoable. | Pick cell ranges, switch rows/columns, edit chart data tables, verify updates without overwriting unrelated cells. |
| 103 | OBJ-10 | P2 | M3 | Missing | Chart appearance and statistical axes | **Conditional.** The bridge exposes several axis and style controls. Verify which chart types have valid axis settings and which options round-trip in each format. | Manage titles, units, log/linear axis settings where supported, gridlines, labels, legends, styles and layouts. Preserve formulas in chart-linked data. |
| 104 | OBJ-11 | P2 | M3 | Missing | Equation editing | **Conditional.** Equation objects exist in the upstream editor. Native authoring plus LaTeX/MathML conversion need a tested API and clear fidelity limits. | Insert and edit supported native equation objects. Probe import/export of LaTeX or MathML representations while keeping equations editable. |
| 105 | OBJ-13 | P2 | M3 | Missing | Object accessibility and metadata | **Conditional.** Alt text is feasible where object metadata is exposed. Verify individual object types and keep its save path separate from visual changes. | Add alt text, meaningful labels, selection navigation and supported object metadata without changing visual layout. |
| 106 | OBJ-14 | P2 | M3 | Verify | Object round trips | **Feasible.** A regression suite can compare saved fixtures and object records. A failing format or object type remains unverified until resolved. | Use fixtures containing transparency, SVG, grouped shapes, connectors, anchored pictures, equations, SmartArt and charts across native save formats. |
| 107 | OBJ-12 | P3 | M4 | Missing | Diagram viewer and export | **Conditional.** The upstream web app has a Visio viewer, but the pinned native app needs a compatible renderer or offline converter before enabling diagram types. | Pan/zoom large Visio/OpenDocument diagrams, browse pages, follow internal links and export image/PDF copies. Prototype editable diagrams separately. |

### Source and interchange

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 108 | SRC-01 | P0 | M1 | Partial | Common code and data formats | **Feasible.** The source editor already saves plain text. Expand routing and chooser metadata before adding format-specific parsing or highlighting. | Open and save the matrix’s source families directly. Test HTML/CSS/JS/TS, Python, TeX, Markdown, JSON, YAML and XML through Sailfish picker and chooser. |
| 109 | SRC-02 | P0 | M1 | Missing | Custom text file creation | **Feasible.** Creating a blank UTF-8 file uses the same source buffer and guarded save path as editing. A custom suffix can fall back to plain text. | Create a blank UTF-8 file with a chosen extension. Use a matching grammar or plain text and retain the correct filename and MIME entry. |
| 110 | SRC-03 | P0 | M1 | Partial | Broad grammar registry | **Conditional.** Filename routing is straightforward. The extent of highlighting and parsing depends on the availability and licensing of ARM64 local grammar libraries. | Reuse installed parsing/highlighting libraries. Map extensions, filenames and aliases, honour explicit language selection and track coverage separately for highlighting and diagnostics. |
| 111 | SRC-04 | P0 | M1 | Partial | Syntax errors and diagnostics | **Conditional.** A diagnostics list already exists. Add a parser and resource limits per language without executing the source being checked. | Use maintained local parsers per language where available. Show accurate line/column positions, click to navigate, and distinguish parser errors from style advice. |
| 112 | SRC-05 | P1 | M2 | Missing | Text search and replace | **Feasible.** The text model supports local search and edits. Use bounded regex handling with an explicit replacement preview and undo. | Add text find/replace, whole-word and case options, line jumps, and optional regex mode with bounded work and explicit preview for replace-all. |
| 113 | SRC-07 | P1 | M2 | Partial | Structured Markdown preview and export | **Conditional.** Formatted Markdown is in the app. Richer local assets, HTML/PDF export and ambiguous Markdown extensions require a sanitised renderer and output tests. | Keep code/preview. Improve tables, task lists, headings, fenced code and locally granted images, and export a usable PDF or static HTML copy. |
| 114 | SRC-08 | P1 | M2 | Missing | Offline HTML preview | **Conditional.** A static sanitised preview is plausible. Full browser execution is outside the offline preview contract, and permitted resource loading needs verification. | Render sanitised HTML/CSS without script execution or network requests. Resolve only permitted local resources and label omitted assets. |
| 115 | SRC-09 | P1 | M2 | Missing | Structured data tools | **Conditional.** A structured view and formatter can use local parsers. Preserve comments and lexical details or tell the user which properties an explicit format action changes. | Tree or folding view for supported JSON/XML/YAML, opt-in formatting and validation, with correct save/reopen for quotes, escaping and Unicode. |
| 116 | SRC-10 | P1 | M2 | Partial | Encodings and whitespace preservation | **Conditional.** BOM and standard newline handling are feasible. Legacy encodings and undecodable spans require verified codec behaviour to prevent silent data changes. | Detect BOM, retain LF/CRLF and trailing newline as configured, offer explicit encoding conversion and avoid silent replacements of undecodable bytes. |
| 117 | SRC-11 | P2 | M3 | Missing | Text to office and tabular export | **Conditional.** Converting simple local rich text and tabular data is plausible with available converters. Template styles, embedded media and data types require fidelity tests. | Convert Markdown/HTML/TXT into editable copies and turn selected CSV/TSV/JSON rows into a workbook. Report layout, type and syntax losses. |
| 118 | SRC-12 | P3 | M4 | Missing | Compare text and source revisions | **Feasible.** A local diff algorithm and existing guarded text save are sufficient. Add conflict checks and test edits, undo and line endings. | Compare two local files side by side or as a unified diff. Review and apply selected safe changes with a clean undo and conflict check. |
| 119 | SRC-13 | P3 | M4 | Missing | Notebook and TeX preview | **Conditional.** Static notebook and TeX preview can use saved outputs or a controlled offline renderer. Running arbitrary notebook code or unrestricted TeX is outside this target. | Preview saved notebook outputs and supported TeX exports offline. Preserve rich data and make any optional rendering a separate, controlled operation. |

Note and markup baseline [OfficeFish PDF handling](https://github.com/newuser124531/officefish/blob/59b41ee/src/documentworker.cpp#L565-L597). Form and ink reference [FjordOffice PDF editing](https://github.com/fsilye/harbour-fjordoffice/blob/f77b7ad/docs/PDF-EDITING.md). Wider PDF features [Euro-Office PDF editor](https://github.com/Euro-Office/web-apps/tree/8e6f4ef/apps/pdfeditor/main/app).

Reference [Euro-Office mobile object and chart tools](https://github.com/Euro-Office/editors-android/tree/07a7502/libgeditors/src/main/java/lib/editors/gbase/ui/activities).

## UI and UX improvements

### Sailfish usability

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 120 | FILE-07 | P0 | M1 | Partial | Actionable open and save failures | **Feasible.** Filesystem and engine return codes already provide inputs. Map specific codes to user-facing remedies and preserve raw error details for local diagnostics. | Explain missing passwords, unsupported format, corrupt file, permission failure, full storage, parser failure and unavailable output separately. |
| 121 | UX-01 | P0 | M1 | Partial | Fast file entry points | **Feasible.** The picker, MIME association, share and recent-file entry points already exist. Consolidate them behind the verified format routes and exercise concurrent activation. | Open from picker, MIME association, share and recent files. Exercise fresh launch, active session with edits, duplicate opens and protected input. |
| 122 | UX-04 | P0 | M1 | Verify | Keyboard and touch selection | **Conditional.** The input API and selection handlers can be improved. Predictor behaviour and cursor hit-testing depend on Sailfish IME and real-device validation. | Test accents, deliberate Shift, composing text, undo, long press, scroll and selection conflicts, and formula references. In a blank R7-Documents DOCX, switching Shift off should allow consecutive lowercase letters on the English and German keyboards. |
| 123 | FILE-12 | P1 | M2 | Partial | Resume position and recent items | **Feasible.** The app already persists recent paths and exposes viewer coordinates. Store a per-editor position and validate it against newer document contents. | Restore page, zoom, worksheet and selection, slide or source cursor as appropriate. Remove single stale entries and clear the full history. |
| 124 | UX-02 | P1 | M2 | Partial | Searchable commands | **Feasible.** Use a single native command registry with names and enablement predicates. The current panels can expose registry entries without changing the engine. | Find and run a command by name and see which editor and selection it applies to. Disable unavailable actions with short explanations. |
| 125 | UX-03 | P1 | M2 | Partial | Contextual editing panels | **Feasible.** Editor state already reports selection types. Reuse the current panels and native input lifecycle, with an explicit focus handover. | Show relevant cell, text, table, picture, slide or PDF controls. Retain the selection and scroll position when switching keyboard and panels. |
| 126 | UX-05 | P1 | M2 | Partial | Physical keyboard and clipboard | **Conditional.** Most shortcuts and plain clipboard operations are available on Qt. Rich clipboard round trips depend on the target app, MIME formats and engine payload handling. | Verify cursor movement, tab/enter, shift selection, undo, search and save shortcuts. Support rich clipboard content between compatible surfaces and plain text fallback. |
| 127 | UX-06 | P1 | M2 | Partial | Device layout and accessibility | **Conditional.** Native Qt Quick accessibility and scalable layout are available. Screen-reader, safe-area and orientation behaviour needs real-device tests at supported scales. | Test small and large displays, notches, portrait/landscape, left/right hands, zoom, contrast, focus order, touch sizes and accessible names. |
| 128 | UX-07 | P1 | M2 | Partial | Native navigation and dialogs | **Feasible.** Existing Silica pages and navigation can handle these flows. Verify callbacks, overlays and keyboard transitions rather than adding a second navigation system. | Keep Silica back gestures, paged/scroll controls, edit exit, restore and confirmation flows working with keyboard and overlays. |
| 202 | UX-12 | P1 | M2 | Missing | First-time Sailfish usability tests | **Feasible.** Give users who know only the Sailfish tutorial a short set of tasks on a test device and observe where they hesitate. | Ask a first-time user to open, create, paste, edit, save and print without guidance. Review the icon, buttons and workflows against Sailfish conventions and record the points where the user needs help. |
| 129 | UX-08 | P2 | M3 | Missing | Themes and recent colour choices | **Feasible.** A hex picker already exists and the engine exposes themes. Store recent swatches locally and check theme-linked output independently. | Add document theme colours and recent swatches alongside the existing hex picker. Verify export and selection-state feedback. |
| 130 | UX-09 | P2 | M3 | Missing | In-app help and safe samples | **Feasible.** Local samples and help can be packaged with the app. Generate capability summaries from the verified registry and avoid duplicating unverified promises. | Provide local examples for common editable formats, explain save modes and show a capability summary from the same registry. |
| 131 | UX-10 | P2 | M3 | Missing | Localisation framework | **Feasible.** Qt 5.6 supports translatable strings and plural forms. Establish British English source strings and test layout, fallback and bidirectional locales. | Retain British English as source UI language. Prepare translation, plural and layout tests for chosen secondary languages. |

### Document navigation

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 132 | DOC-17 | P1 | M2 | Partial | Document search and reading view | **Feasible.** Find is already bound and the pinned engine has mobile-view tests. Separate read-only search from write actions and retain logical anchors when toggling reflow. | Search in view mode with next/previous and visible matches. Add mobile reflow with a reliable return to page layout and the same logical reading position. |
| 133 | DOC-23 | P2 | M3 | Partial | Advanced navigation and statistics | **Feasible.** Outline and statistics already work in the word editor. Add render-backed thumbnails, selection counts and explicit navigation actions. | Add a page thumbnail list, heading-level filters, selection counts and readable footnote/TOC navigation. Check words, paragraphs and character counts. |

### Spreadsheet interaction

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 134 | SHEET-02 | P0 | M1 | Partial | Enter values and formulas | **Feasible.** The formula bar and tap-to-reference handling already exist. Add range and cross-sheet addressing, and separate composition from commit on the actual IME. | Editing remains responsive with the keyboard open. Tap or drag cells to pick references, switch sheets to insert a qualified reference and preserve the original edit until commit/cancel. |
| 135 | SHEET-01 | P1 | M2 | Partial | Cell and range selection | **Feasible.** The current sheet viewer already exposes selection and grid coordinates. Extend the touch logic and validate merged and frozen regions on the phone. | Reliable drag handles, row/column headers, select-all, keyboard range extension and merged-cell hit testing while zoomed or frozen. |
| 136 | SHEET-03 | P1 | M2 | Partial | Formula discovery and help | **Feasible.** The engine supplies the function names. Autocomplete can reuse them, with categories and argument metadata from a vetted offline catalogue. | Keep the engine-backed function picker. Add inline autocomplete, categories, argument hints and actionable parse/error feedback. |

### PDF reading and form interaction

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 137 | PDF-01 | P0 | M1 | Partial | Reader and edit entry points | **Feasible.** The current PDF engine and canvas already provide the basic reader. Persist the anchor and keep viewer/edit transitions explicit, following the tested FjordOffice pattern. | Preserve continuous/page mode, zoom and scroll. Open on the last page, emphasise a deliberate edit transition, and preserve the anchor when changing modes. |
| 138 | PDF-02 | P1 | M2 | Missing | Text find, outline and page thumbnails | **Feasible.** Text-layer search and outline data are available through upstream PDF readers. Use the existing tile renderer for thumbnails and handle image-only pages clearly. | Search selectable text with match counts and navigation, tap outline entries and browse thumbnails. Keep text search responsive on long files. |
| 139 | PDF-03 | P1 | M2 | Missing | Links and document navigation | **Feasible.** FjordOffice demonstrates link destinations and outline handling. Resolve internal anchors locally and validate web destinations before hand-off. | Follow internal destinations with jump-back history. Show and confirm external targets before opening them. Handle rotated pages and links during editing. |
| 140 | PDF-09 | P1 | M2 | Missing | Form navigation and validation | **Feasible.** Required fields and field rectangles are already available upstream. Navigation and focus can be implemented in QML with zoom and rotation tests. | Previous/next field, next required field, visible focus, empty/invalid markers and clear/reset with confirmation. Verify coordinates after zoom and rotation. |

### Object editing gestures

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 141 | OBJ-02 | P1 | M2 | Missing | Object selection and handles | **Feasible.** Upstream has drawing handles and OfficeFish already maps page coordinates. Use shared hit testing for drag, resize and zoomed selections. | Tap, drag and resize reliably across zoom levels. Constrain aspect ratio when chosen and keep viewport and selection in sync. |

### Source editing interaction

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 142 | SRC-06 | P1 | M2 | Partial | Comfortable source editing | **Feasible.** The source editor already supports zoom and wrapping. The remaining items are local text layout, selection and shortcut work. | Preserve zoom and wrap, add visible wrap toggle, indentation guides, whitespace view, bracket matching, undo/redo and physical keyboard shortcuts. |

## Verification and release

| No. | ID | Priority | Milestone | Status | Work item | Feasibility and reason | Acceptance |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 143 | QA-01 | P0 | M1 | Partial | Per-format fixtures and labels | **Feasible.** Generate fixtures and capability checks from the registry. Fixture readiness is measurable separately from passing implementation tests. | A numbered fixture for every enabled extension checks the declared operations. Keep screenshots/examples, supported MIME entries and release claims aligned with results. |
| 144 | QA-02 | P0 | M1 | Partial | Reopen and independent reader checks | **Conditional.** Host reopen tests can be automated immediately. Independent applications and on-device save/reopen need available versions and executed test runs. | Open, edit, save and reopen the same-format or converted output. Compare structure, values and visible layout in the appropriate second reader. |
| 145 | QA-03 | P0 | M1 | Verify | Actual Sailfish Jolla smoke test | **Conditional.** Use the ARM64 RPM and actual Sailfish Jolla. A host test cannot stand in for the phone, keyboard, screen or Sailjail configuration. | Install ARM64 RPM and test launches, file chooser, recent files, save/replace, clipboard, keyboard and scroll in flight mode. Record device and app version. |
| 146 | QA-08 | P0 | M1 | Partial | Packaging, licensing and release integrity | **Feasible.** The existing RPM workflow already stages inputs and metadata. Add reproducible manifest checks and verify source/RPM matching and upgrade paths. | Keep pinned dependencies and notices, publish matching source and checksums, and verify upgrades and Harpoon installation from a test release. |
| 147 | QA-04 | P1 | M2 | Partial | Hostile input and isolation | **Conditional.** Malformed-file fixtures, resource bounds and isolation are practical. Complete parser safety is not a verifiable guarantee for all untrusted inputs. | Handle malformed containers and oversized content, bound parsing work, disable automatic external actions, and exercise unsupported/encrypted cases. |
| 148 | QA-05 | P1 | M2 | Verify | Data integrity and fault injection | **Feasible.** Disk, write, conversion and activation failures can be injected through existing test seams. Device-only failures still need a small manual pass. | Simulate low disk, app kill, interrupted writes, source changes, name collisions, converter failure and concurrent activation. Originals and recoverable work survive. |
| 149 | QA-06 | P1 | M2 | Verify | Performance and resource tests | **Conditional.** Instrumentation is straightforward. Credible budgets depend on measurements with large, representative and repeatable fixtures on the Jolla. | Record open, first render, navigation, edit feedback and save times on the target Jolla for long PDFs, large sheets and complex decks. Set budgets from those measurements. |
| 150 | QA-07 | P1 | M2 | Partial | Offline and privacy checks | **Conditional.** Static permissions and offline fixtures can be checked now. Runtime network and recovery-location assurance requires installed-package inspection and device testing. | Confirm no unintended network fetches, correct Sailjail permissions, local recovery, redacted diagnostic output and no metadata leaks in cleaned sharing copies. |
| 200 | QA-11 | P1 | M2 | Missing | Harpoon Store catalogue listing | **Conditional.** The community catalogue manages discovery. Listing depends on its submission process and accepted metadata. | Submit the listing, verify that OfficeFish is discoverable by name and install the linked ARM64 release from the catalogue in Harpoon. |
| 201 | QA-12 | P1 | M2 | Missing | Public GitHub issue and contribution workflow | **Feasible.** GitHub issues, branches and pull requests can track development and accept community reports. | File confirmed bugs and accepted requests with reproduction steps and tracker IDs. Link active branches, pull requests and release notes so a contributor can follow the work. |
| 151 | QA-09 | P2 | M3 | Verify | Integration and compatibility evidence | **Feasible.** A fixture manifest and recorded results are simple to maintain. Mark separate results for pinned engine, reference application and phone. | Record each fixture’s application provenance, input/output format, engine revision, host/device result and known limitations. Use the record to update the compatibility matrix. |
| 199 | QA-10 | P2 | M3 | Missing | Jolla Harbour validation and Store submission | **Conditional.** The RPM can be checked with the Harbour validator. Approval depends on packaging, permissions, dependencies and Harbour review. | Validate installation paths, shared libraries, QML modules and permissions. Resolve validator failures and submit the package to Harbour for review. |

### Required evidence before closing a row

1. **Open and act.** The feature can be reached from its normal entry point with a representative fixture.
2. **Save and verify.** Output reopens in OfficeFish and, where applicable, a second application. Structure and fidelity checks match the declared capability.
3. **Handle failure.** Cancelling, invalid input and interrupted writes leave the original and recoverable work in a consistent state.
4. **Record the result.** Add the build, fixture, device or host, expected result and actual result to the corresponding feature ID. Update the published compatibility description only after the relevant checks pass.

## File-format compatibility

**Same-format** means a native file reopened after saving in its original family, with changes and required structure preserved. **Edit as copy** means import into the specified output and leave the input intact. **Preview** means read-only rendering. **Create** means a blank native file that passes the same save/reopen checks. Format proposals are targets, including where related upstream products already support conversion. Extension groups should get separate fixtures and pass records.

### Word-processing formats

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 152 | P0 | M1 | DOCX, ODT | View, edit, save | Layout, headings, tables, links | Create A4 defaults, edit and save same-format, export DOCX/ODT/PDF | **Feasible.** Both core read/edit/save paths exist. Add templates and verify ODT-specific layout and cross-format export. |
| 153 | P0 | M1 | RTF | View, edit, save with formatting limits | Rich text with a fidelity warning where needed | Create a basic RTF, edit and save same-format. Offer DOCX/ODT for richer content | **Feasible.** Basic RTF already opens and saves. Limit same-format claims to supported RTF structure and offer DOCX/ODT for richer work. |
| 154 | P0 | M1 | DOC | View and edit to DOCX | Legacy Word preview | Edit as DOCX or ODT copy, export PDF | **Feasible.** The verified native workflow edits a converted DOCX copy. ODT/PDF output can run from that copy after conversion tests. |
| 155 | P1 | M2 | DOTX, OTT | Missing | Template preview | Instantiate a DOCX/ODT document. Create/edit/export templates after round-trip tests | **Conditional.** The upstream catalogue supports templates. Verify template creation and macros-inert instantiation in the pinned app before enabling native template output. |
| 156 | P1 | M2 | DOT | Missing | Legacy Word template preview | Instantiate or edit as DOCX/DOTX copy | **Conditional.** The legacy converter must open the template reliably. Instantiate a modern copy and leave original-format writeback outside the planned route. |
| 157 | P1 | M2 | DOCM, DOTM | Missing | Preview document/template content with macros inert | Edit as DOCX/DOTX copy first. Preserve macro-enabled originals through a fixture-verified same-format path only | **Conditional.** Editing a modern copy is supported upstream. Same-format preservation needs macro-package and signature-retention fixtures, with macros disabled during editing. |
| 158 | P2 | M3 | FODT, SXW, STW | Missing | Preview via offline import | Edit as ODT/DOCX copy. Probe direct FODT output | **Conditional.** Available upstream import paths need pinned-converter tests. Direct FODT output remains conditional on writer support. |
| 159 | P2 | M3 | PAGES | Missing | Preview current and legacy iWork packages | Edit as DOCX/ODT copy. Report dropped layout or objects | **Conditional.** The format catalogue documents conversion to DOCX. Native Pages writeback has no route in the pinned stack. Test legacy and current imports separately. |
| 160 | P2 | M3 | WPS, WPT, HWP, HWPX, HML | Missing | Probe reader and converter for each variant | Edit as DOCX/ODT copy where conversion passes fixtures | **Conditional.** These variants use different importers. Enable individual formats as the pinned build passes layout, tables, fonts and copy-export tests. |

### Spreadsheet formats

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 161 | P0 | M1 | XLSX, ODS | View, edit, save | Values, formulas, tabs, frozen panes, charts | Create, edit and save same-format. Export XLSX/ODS/PDF and one sheet as CSV/TSV | **Feasible.** Both core read/edit/save paths exist. Add blank workbooks and verify formulas, charts and type retention on same-format save. |
| 162 | P0 | M1 | XLS | View, edit, legacy save path | BIFF workbook with meaningful failure messages | Keep the verified same-format path. Offer XLSX/ODS when features exceed BIFF round-trip coverage | **Feasible.** The legacy save path already exists for a tested subset. Use XLSX/ODS for workbook features outside that subset. |
| 163 | P0 | M1 | CSV, TSV, TAB, PSV | CSV only | Grid and raw text views with encoding/delimiter preview | Create and edit tabular text, preserve chosen dialect. Export XLSX/ODS for workbook features | **Feasible.** CSV editing exists. TSV/TAB/PSV can share a delimiter-aware parser and writer, with tests for multiline fields, quoting and encodings. |
| 164 | P1 | M2 | XLTX, OTS | Missing | Template preview | Instantiate XLSX/ODS. Create/edit/export templates after round-trip tests | **Conditional.** Use the upstream template routes after verifying that styles and formula references survive instantiation and writing. |
| 165 | P1 | M2 | XLT | Missing | Legacy Excel template preview | Instantiate or edit as XLSX/XLTX copy | **Conditional.** Verify legacy template conversion and create an XLSX/XLTX copy. Native XLT authoring has no current plan. |
| 166 | P1 | M2 | XLSB | Missing | Probe binary workbook reader first | Edit as XLSX initially. Enable XLSB output after binary round-trip tests | **Conditional.** Upstream compatibility is promising, but verify binary workbook reads and independent reopen before enabling XLSB output. |
| 167 | P1 | M2 | XLSM, XLTM | Missing | Preview workbook/template content with macros inert | Edit as XLSX/XLTX copy first. Gate same-format output on preservation tests | **Conditional.** Macro-inert conversion to XLSX/XLTX is the first route. Original-format edits require fixtures for embedded macro packages and preserved relationships. |
| 168 | P2 | M3 | FODS, SXC, ET, ETT | Missing | Preview via offline spreadsheet import | Edit as ODS/XLSX copy. Probe direct FODS output | **Conditional.** Matrix support is a starting point for import. Test formula, type and table fidelity and verify a local FODS writer before offering it. |
| 169 | P2 | M3 | NUMBERS | Missing | Preview Apple Numbers with sheet/table mapping | Edit as XLSX/ODS copy. Warn about unsupported formulas or media | **Conditional.** An upstream conversion route can yield XLSX. Native Numbers writeback has no route in the pinned stack, and complex tables and formulas need fixtures. |
| 170 | P2 | M3 | SpreadsheetML XML | Missing as workbook | Detect workbook XML and distinguish it from ordinary XML | Edit as XLSX/ODS copy. Keep raw XML editing available separately | **Conditional.** Identify workbook namespaces before routing. Validate the specific XML dialect and conversion before creating an editable XLSX/ODS copy. |

### Presentation formats

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 171 | P0 | M1 view · M2 edit | PPTX, ODP | Missing | Thumbnails, swipe, fit slide, zoom, speaker notes and last slide | Create, edit and save same-format after round-trip tests. Export PDF and selected slides as images | **Conditional.** Viewing is feasible with the bundled slide SDK and FjordOffice precedent. Same-format editing still needs native authoring and verified PPTX/ODP output. |
| 172 | P0 | M1 view · M2 edit | PPT, PPS | Missing | Legacy deck and slideshow preview | Edit as PPTX/ODP copy and export PDF | **Conditional.** Legacy preview can use upstream conversion after format fixtures. Edit the PPTX/ODP copy and test links, media and notes. |
| 173 | P1 | M2 | PPSX | Missing | Open in slideshow with a route back to overview | Edit as PPTX copy with slideshow output after round-trip tests | **Conditional.** Slideshow viewing depends on the slide route; verify preserving hidden slides and playback properties before offering PPSX export. |
| 174 | P1 | M2 | POTX, OTP, POT | Missing | Template preview | Instantiate PPTX/ODP. Create modern template output after round-trip tests | **Conditional.** Instantiate PPTX/ODP from tested templates first. Writing modern templates needs separate layout-master and metadata checks. |
| 175 | P1 | M2 | PPTM, PPSM, POTM | Missing | Preview slides with macros inert | Edit as PPTX/PPSX/POTX copy first. Gate original-format saves on preservation tests | **Conditional.** Use macro-inert viewing and modern copies first. Keep original-format save gated on proving payload preservation without execution. |
| 176 | P2 | M3 | FODP, SXI, DPS, DPT | Missing | Preview via offline presentation import | Edit as PPTX/ODP copy. Probe direct FODP output | **Conditional.** Enable variants individually through tested importers. Direct flat-ODF output needs a separate writer test. |
| 177 | P2 | M3 | KEY | Missing | Preview Apple Keynote with fonts and object fallback | Edit as PPTX/ODP copy. Report transition/font substitutions | **Conditional.** Upstream supports conversion to PPTX. Native Keynote writeback has no route in the pinned stack, and animation, font and layout fidelity require tests. |

### PDF and fixed-layout formats

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 178 | P0 | M1–M3 | PDF | View, notes, yellow highlight, limited conversion of pages | Search, outline, thumbnails, links, passwords and accessible navigation | Same-format annotation, form filling, drawn signature, page organisation and editable objects. Create via export or from selected pages/images | **Conditional.** Viewing and basic annotations already work. Full page/object editing is bounded by the content and the native editor APIs. |
| 179 | P1 | M2 | AcroForm PDF | Forms unsupported | Recognise and highlight fields | Fill and save fields. Add a form designer with field names, types and tab order in M3 | **Conditional.** Standard filling is feasible with existing engine support. The row also includes field authoring, which needs native design bindings and independent validation. |
| 180 | P2 | M3 | PDF/A and scanned PDF | General PDF entry point | Identify archival profile. View scans and existing text layers | Preserve original, save a PDF copy for edits. Export a validated PDF/A variant or searchable OCR copy | **Conditional.** Preview is practical. Archival conformance and searchable OCR copies require suitable offline tools and independent verification. |
| 181 | P2 | M3 | XFA and PDF portfolios | Unverified | Detect XFA and list portfolio entries without auto-opening content | Probe offline viewer support. Extract an attachment by explicit action and edit supported entries separately | **Conditional.** Detecting the container is feasible. Dynamic XFA fill and portfolio handling need verified library support and an explicit extraction path. |
| 182 | P2 | M3–M4 | XPS, OXPS, DJVU, DJV, OFD | Missing | Preview with page navigation and search where a text layer exists | Annotate/edit through PDF conversion where fidelity permits. Preserve originals | **Conditional.** FjordOffice proves several viewing routes and upstream lists OFD. Individually verify conversion accuracy and PDF output before enabling edit-as-copy. |
| 183 | P3 | M4 | PS, EPS | Missing | Probe an isolated offline renderer | Export an editable PDF or SVG copy where appropriate | **Conditional.** Requires an isolated offline renderer that handles untrusted page descriptions. Editable PDF/SVG output depends on the conversion result. |

### Text and source formats

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 184 | P0 | M1 | TXT, TEXT, LOG | TXT only | Plain text with encoding preview, wrap toggle and find | Create/edit/save same-format with BOM and newline handling. Export TXT/PDF | **Feasible.** Plain-text support already exists. Add extension aliases and test encoding, line endings and export. |
| 185 | P0 | M1 | MD, MARKDOWN, MDOWN, MKD | MD and MARKDOWN code and preview | Code and offline formatted preview | Create/edit/save original text. Add offline PDF/HTML export with local asset handling | **Feasible.** The existing code and preview modes can accept aliases. Packaged renderers and local asset tests can cover supported export. |
| 186 | P0 | M1 | HTML, HTM, CSS, SCSS, SASS, LESS | Missing | Source view and script-free local HTML preview | Create/edit/save source. Import HTML into a rich document only through an explicit copy operation | **Conditional.** Plain source editing is straightforward. Script-free rendering and rich-document import need sanitisation, local asset controls and format tests. |
| 187 | P0 | M1 | JS, MJS, CJS, JSX, TS, TSX, PY, PYW, TEX, BIB, STY, CLS | PY and TEX only | Source viewing with grammar selection | Create/edit/save same-format. Add bounded local syntax diagnostics for available parsers | **Feasible.** All can be edited as text via the existing source editor. Language-aware highlighting and diagnostics are enabled only for packaged parsers. |
| 188 | P0 | M1 | JSON, JSONC, YAML, YML, TOML, XML, XSD, XSL, XSLT, INI, CONF, CFG, ENV, PROPERTIES | Missing | Source and structure view for supported data/config grammars | Create/edit/save same-format. Add syntax checks and optional formatting | **Feasible.** Basic text editing is feasible. Expose optional structural tools per parser, and preserve comments and encodings or disclose formatting changes. |
| 189 | P1 | M2 | SH, BASH, ZSH, FISH, PS1, SQL, R, RMD, IPYNB, LUA, RB, PHP, PL, AWK | Missing | Source view. Notebook source and static output preview | Create/edit/save scripts as text. Probe structured notebook editing with output preservation | **Conditional.** Raw text editing is feasible. Structured notebook viewing and editing must preserve outputs, metadata and kernels without executing notebook cells. |
| 190 | P1 | M2–M3 | C, H, CC, CPP, CXX, HPP, CS, JAVA, KT, KTS, SWIFT, GO, RS, DART, DIFF, PATCH, QML, SVELTE, VUE, RD, RST, ADOC, ASC, ORG | Missing | Grammar-aware source viewing | Create/edit/save same-format with generic text fallback | **Feasible.** Plain text save is feasible for every listed type. Grammar-specific features are additive and depend on individually available grammars. |
| 191 | P1 | M2 | Makefile, Dockerfile, CMakeLists.txt, .gitignore and extensionless UTF-8 | Missing as general source files | Recognise common names, shebangs and Unicode text | Open as text by choice, create with a custom name and retain bytes outside edited spans where feasible | **Feasible.** Add filename detection and an explicit source-editor route. Preserve the chosen name, including hidden files and unusual suffixes. |

### Publishing and e-book formats

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 192 | P2 | M3 | MHT, MHTML, EPUB, FB2, XHTML | Missing | Sandboxed local document/e-book preview, chapter navigation where applicable | Edit as DOCX/ODT/HTML copy. Probe same-format e-book re-export and validate structure | **Conditional.** Upstream conversion is plausible. A local safe viewer must handle embedded assets, chapters and references; independently test re-export. |
| 193 | P3 | M4 | MOBI, AZW3 | Missing | Probe read-only support for unprotected e-books | Export a supported copy only when the converter can do so reliably | **Conditional.** An offline unprotected-book reader is needed. Offer edit-as-copy only for variants that pass chapter and text fidelity tests. |

### Diagrams and images

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 194 | P1 | M2–M3 | SVG, PNG, JPG, JPEG, GIF, WEBP, BMP, TIFF, TIF, HEIC, HEIF, AVIF | Missing as standalone office assets | Preview and insert. Preserve orientation, transparency and first-frame/full-animation distinctions | Support crop, rotate and resize in OfficeFish. Export controlled PNG/JPEG/PDF copies. SVG remains editable as source | **Conditional.** Qt 5 and packaged codecs cover a subset. Verify HEIC/AVIF, multi-page or animated data and transparency before enabling an edited export for each type. |
| 195 | P2 | M3–M4 | ODG, FODG, VSDX, VSDM, VSSX, VSSM, VSTX, VSTM | Missing | Read-only diagram viewer with page and layer awareness where supported | Export PDF/SVG/PNG. Probe dedicated diagram editing with layer and connector preservation | **Conditional.** The upstream web viewer is evidence for some formats. Sailfish needs a native renderer or offline converter and cannot claim connector/layer editing until tested. |
| 196 | P3 | M4 | VSD, VDX, DRAWIO | Missing | Probe legacy Visio and diagrams.net import | Export a converted diagram. Enable original-format editing only after fixture tests | **Conditional.** Use separately verified importers. Complex linked shapes and legacy stencils require independent layout and export checks. |

### Specialist data

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 197 | P3 | M4 | JSONL, NDJSON, DBF, PARQUET, SQLite tables | Missing | Probe bounded read-only tabular preview | Import a selected table into CSV/XLSX/ODS. Keep raw source editing for line-delimited JSON | **Conditional.** Line-delimited JSON can use the source path. DBF, Parquet and database-table previews need local readers, memory budgets and faithful copy export. |

### External or protected content

| No. | Priority | Milestone | Formats | OfficeFish 0.2.3 | Viewing target | Editing, creation and output target | Feasibility and reason |
| --- | --- | --- | --- | --- | --- | --- | --- |
| 198 | P3 | M4 | GDOC, GSHEET, GSLIDES, protected e-books | External reference or protected container | Identify and explain what can be opened locally | Accept user-provided DOCX/XLSX/PPTX/PDF or unprotected exports | **Not feasible.** Cloud pointers hold references, not an offline document payload. Protected e-books require an authorised reader. Use a user-provided office or unprotected export. |

Desktop documentation is evidence for candidate routes. The pinned engine and Sailfish build determine which routes pass. [Format catalogue](https://github.com/ONLYOFFICE/document-formats) · [Document formats](https://helpcenter.onlyoffice.com/docs/userguides/document-editor/helpful-hints/supported-formats) · [Spreadsheet formats](https://helpcenter.onlyoffice.com/docs/userguides/spreadsheet-editor/helpful-hints/supported-formats) · [Presentation formats](https://helpcenter.onlyoffice.com/docs/userguides/presentation-editor/helpful-hints/supported-formats)

## Feasibility limits

| Requirement | Assessment | Tracked route |
| --- | --- | --- |
| Open a Google Docs, Sheets or Slides pointer offline | Not feasible. A pointer does not carry the accessible document contents. | Target 198 accepts a local office export instead. |
| Open or edit a protected e-book without its authorised reading environment | Not feasible within this offline editor. The required provider access or licence is outside this workflow. | Target 198 handles the supplied unprotected export. |
| Save edited Apple iWork files back as Pages, Numbers or Keynote | Not feasible with the pinned stack. The documented routes import these files and write other formats. | Conditional copy routes: 159 PAGES, 169 NUMBERS, 177 KEY. |
| Guarantee lossless conversion or spreadsheet behaviour for every input | Not feasible as a universal guarantee. Formats differ and some source constructs have no equivalent writer or evaluator. | Target 011 reports known losses. Target 038 verifies formula behaviour by fixture. |

## References

- OfficeFish release, source and current file handling. [0.2.3 release](https://github.com/newuser124531/officefish/releases/tag/v0.2.3) · [Baseline source](https://github.com/newuser124531/officefish/tree/59b41ee261d533a2cc4308b147d5c0502a53c226) · [Save, editor and format paths](https://github.com/newuser124531/officefish/blob/59b41ee/src/documentworker.cpp)
- FjordOffice reference for native patterns, supported operations and open device testing. [0.27 source](https://github.com/fsilye/harbour-fjordoffice/tree/f77b7ad66c0810a0ac915e59eac6aa9d050946dd) · [PDF editing](https://github.com/fsilye/harbour-fjordoffice/blob/f77b7ad/docs/PDF-EDITING.md) · [Phone checklist](https://github.com/fsilye/harbour-fjordoffice/blob/f77b7ad/docs/GJENSTAAR.md) · [0.27.1 ODT creation](https://github.com/fsilye/harbour-fjordoffice/commit/52cb5e3499a13b248ea0eb159db39c097ff1a3c4)
- Euro-Office proof points for engine and editor features. [Engine revision and tests](https://github.com/Euro-Office/editors-engine/tree/10d091199fe1449378a691ac5b6a5ddbd1b4f4a4) · [Android editors](https://github.com/Euro-Office/editors-android/tree/07a75021f55cf604b3dae5a26ef74383eae69110) · [Web editors](https://github.com/Euro-Office/web-apps/tree/8e6f4ef880f6f921f407bcc837b07832a1d93847)
- Candidate format and platform documentation. [Format catalogue](https://github.com/ONLYOFFICE/document-formats) · [Sailfish application permissions](https://docs.sailfishos.org/Develop/Apps/Application_Permissions/)
