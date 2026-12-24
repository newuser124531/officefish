# Device testing

Install the release candidate on an ARM64 Sailfish device. For a Harpoon
prerelease, enable prereleases in the OfficeFish entry. Open the sample
documents in flight mode.

| Check | Expected result |
| --- | --- |
| Picker, native **Open with**, **Share** and recent files | Each entry point opens the same local document. Multiple file requests queue while editing. Cancelling leaves the active document and edits intact. |
| Create document and duplicate confirmation | Choose Text document, switch to Spreadsheet, then choose a format from each group. Create and reopen DOCX, ODT, RTF, XLSX, ODS, CSV, TSV, TXT, MD and a custom source name without an extension. Try an existing name in a writable folder and then cancel. |
| Same-format save and export | Edit and reopen DOCX, ODT, XLSX, ODS, RTF and XLS. Export a legacy DOC as DOCX or ODT. Reopen exported files in an independent reader. |
| Spreadsheet formula | Enter a formula with the keyboard open. Tap a cell, select a range and switch sheets to insert a reference. Commit and reopen the workbook. Cancel a second formula. |
| Table import | Check a UTF-16 TSV, a pipe-separated file, and a semicolon CSV with decimal commas and quoted line breaks. Save a change and check the raw file. |
| Reading mode | Open a long PDF or document. Change modes from the toolbar and directly from Document options. The menu should stay open and the page should stay in place. Close and reopen the document. Check the restored mode, page, zoom and offset. Add and edit a note in an unprotected PDF. |
| Password | Use a missing, wrong and correct password on a supported DOCX, XLSX, PPTX and PDF. Check that the input files stay intact. The SDK fixture password is officefish-fixture. |
| Presentations | Create and reopen PPTX and ODP. Add, duplicate, move, hide and delete slides. Change a layout, edit a text box and notes, reopen the result, and export a slide or PDF range. |
| 0.2.20 home and toolbar | Cold-start with recent files in portrait and landscape. Scroll the list and confirm the title and both launch buttons stay in view. Tap each corner of Tools and Format. Check that the quick toolbar remains in place while switching selection and typing. Swipe back from Insert in ODT and Shapes and pictures in PDF to return to their parent menus. |
| 0.2.20 drawing edits | In an editable PDF, drag a rectangle and a thin line, change the rectangle's fill, undo and redo, then reopen the saved file. Drag a chart in ODS and check its position after reopening. In continuous ODT view, drag an inline picture and a floating picture onto another page, then resize both. Test a protected sheet and PDF page to confirm the editing locks. |
| 0.2.19 selection and clipboard | Select Word and slide text and use Copy, Cut, Paste and the bin. Repeat with a shape and with ODS cells. Confirm that Copy preserves a chart in the active file, that pasting into another editor uses plain text where available, and that Undo restores deleted content. |
| 0.2.19 PDF objects | Open an editable PDF, add text on a portrait and a rotated page, and type immediately. Use the selector to move and resize a line and signature. Select an ink stroke and delete it with the bin. Save, reopen and check the edits in a second PDF reader. Check that locked pages and read-only fields still reject edits. |
| 0.2.19 navigation | Swipe from the left edge of an ODT Tools submenu. Search for “font size” in ODT and “function” in ODS. Move a floating ODT shape across a page break and a PPTX text box within a slide. Drag a PDF page and a presentation slide across several screenfuls and save both files. |
| 0.2.19 recovery and home | Long-press one recovery draft, select another, cancel once, then confirm discard. The selected drafts disappear, and the other drafts and original files remain. Check Home in portrait and landscape. |
| 0.2.18 drag and page organiser | Drag a selected signature from its centre and resize it from its corner. Repeat with a form field and a PDF text box on portrait and rotated pages. Reorder the first page to the end of a long PDF and back, confirm the thumbnails, and reopen the saved PDF. Open Insert under Tools in an ODT and use the drawer's back arrow. |
| 0.2.17 editor controls | In portrait and landscape, open Tools and Format, toggle bold/italic/underline, change size, and undo or redo with the icons. Check that Done offers to save and that Tools retains paste. |
| 0.2.17 PDF objects | On ordinary and rotated pages, insert a text box and type immediately. Add a signature and a two-point line. Select the signature, a text box, and an editable form field. Move, resize, and rotate where available. Undo and redo, then reopen in an independent PDF reader and verify marks, positions, and field values. |
| 0.2.17 document signatures | Draw a signature in DOCX and ODT, move and resize it with the arrow selected, then continue typing. Reopen and check size, wrapping, and transparency. |
| 0.2.16 slide authoring | In PPTX and ODP, add a slide from the layout gallery, insert and style a table, and apply a design, theme colour, background and slide size. Save and reopen in OfficeFish and a second reader. Use the filmstrip to navigate quickly through a long deck. |
| 0.2.16 slideshow | Set click and timed advance on different slides. Hide an intervening slide. Present in portrait and landscape, check fade, push and wipe when advancing, then navigate back, and verify timed advance, next-slide thumbnail and notes. |
| 0.2.16 workbook data | Select headings and data, sort by two keys, filter by a displayed value, clear it and create a table. Add a list and a numeric validation rule, a named range and conditional formatting. Remove duplicates, group rows and create a pivot. Change the source and refresh it. Save and reopen XLSX and ODS in OfficeFish and a second reader. |
| 0.2.16 worksheet input and charts | With the keyboard open, Enter commits and advances while the tick commits in place. Verify formulas with referenced cells in both cases. Insert a chart, adjust labels and axes, save and reopen the same workbook. |
| 0.2.16 imports and recovery | Open FODT, FODS, FODP and XLSB while offline. Verify the source is preserved when saving the edited copy. Terminate OfficeFish during a large open, relaunch and retry. Remove a recent input elsewhere and check its unavailable state in the library. |
| PDF tools | Find text and follow an outline and an internal link. Try external link confirmation, zoom and rotation. Fill text, choice and checkbox fields. Draw, erase and undo ink. Place, move, resize and delete a signature. Reopen the saved file in a second reader. |
| Draft recovery | Edit each editor type, allow time for a checkpoint, terminate the app and reopen it. Restore a draft, save a copy and discard another draft. Change the original externally, then verify that restoring a draft cannot replace the changed file. |
| Source | Create and reopen JS, CSS, PY, TEX, JSON and Markdown. Edit a Makefile, a hidden ignore file and an extensionless Python script. Verify mixed line endings after saving, and reopen at the last caret and scroll position. Try regex captures, invalid patterns, replacement preview, replace all and undo. Verify Markdown preview and export in flight mode. |
| 0.2.15 Word ribbon | Type with the keyboard open, open and close the ribbon, and rotate the phone. Confirm the caret and selection remain in place. Select a table, image and header, drag to size a table, and insert page numbers at each header/footer position. Test suggestions and keyboard language changes. Reopen the saved DOCX and ODT and verify RTF/TXT exports. |
| 0.2.15 PDF editing | Enter Edit from a zoomed page in the middle of a long PDF. Fill the rotated form, save with one required field empty, and confirm the count. Move a page with an annotation, rotate it, insert and delete a blank page, and undo. Place, move and resize a signature. Reopen the output in an independent reader. |
| Word layout | Set a custom bullet, change list level and start numbering at 7. Insert odd and even section breaks and change column spacing. Set header and footer distances and restart page numbering in one section. Insert a page count. Follow footnotes and endnotes in both directions. Reopen DOCX and ODT and compare the results. |
| Style previews | Choose a Word table size on the grid and pick a style. Apply a cell style to a spreadsheet range, then save and reopen both documents. |
| Document formatting and comments | Change page setup, paragraph spacing, direction and indentation. Add a comment on selected text, edit it, reply, resolve and reopen it. Save a DOCX and inspect the reopened document. |
| Workbook tools | Merge and undo. Change alignment, text angle and cell style. Duplicate, reorder and colour tabs, then hide and show a tab. Check restored scroll and cell selection while switching sheets. Save and reopen in an independent reader. |
| 0.2.8 worksheets | Paste text with empty and numeric cells, then copy a workbook range and try values, formulas, formats and transpose. Drag fill and resize a header. Select a merged range with frozen rows and columns. Enter a malformed formula and correct it. Add a cell comment, reply, edit, resolve and reopen it in XLSX and ODS. |
| 0.2.8 PDF and reviews | Open `tests/fixtures/rotated-form.pdf`. Jump to the required field and the invalid numeric field in both reading modes. Correct the value, add a free-text box, change its font and reopen the file. Filter tracked changes by author and select, accept or reject a change. |
| 0.2.8 objects and source | Take portrait and landscape photos in a document, workbook and slide. Check orientation, aspect ratio and output in a second reader. Draw a connector between two shapes and move one shape. In a source file, toggle whitespace and guides, match brackets and use the physical keyboard shortcuts. |
| 0.2.9 keyboard regression | On Sailfish OS 5.2.0.23, open the R7-Documents blank DOCX from [forum post 31](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/31). Test the English and German keyboards. Turn Shift off, type several lowercase letters, use Shift for a deliberate capital, then enter an accented character. Repeat in an OfficeFish-created ODT and reopen the saved files. |
| 0.2.9 create, paste and print | Copy several lines of email text, including a blank line and mixed-case words. Create an ODT. It opens for editing. Tap Paste, undo once and paste again. Use Print before saving, select SeaPrint with its share plugin installed, and confirm that the PDF and printed page include the pasted text. Save the ODT, reopen it and check the same content. Cancel a second print from the sharing sheet and check that the document remains editable. |
| Cancel conversion | Cancel a large Open or Export while the converter runs. Retry the operation. Cancel a Save and verify that your edits stay open and the original file is unchanged. |
| Language | Choose Português in the library, restart, verify translated common controls, then switch back to Follow system. |
| Output | Reopen the generated PDF, PNG and HTML, share the generated file and send a PDF to an installed print target. |

Sailjail declares camera permission at launch. The camera starts when the user
opens Take a photo. The captured image is staged in a private temporary
directory and imported through the normal picture decoder.

Collect relevant logs using the Jolla’s SSH address. Review the output for
file paths or other private details before sharing it.

```sh
ssh "$JOLLA_SSH_TARGET" 'journalctl --user -b --no-pager | grep -Ei "harbour-officefish|officefish" | tail -80'
```

## P0 acceptance checks

| Tracker items | Packaged verification and device checks |
| --- | --- |
| 001, 002, 109, 121 | Compare the desktop MIME declarations with the registry. Run the numbered extension fixtures and test duplicate opens, Save a copy and open, and protected input on the Jolla. An arbitrary custom suffix uses the in-app plain-text route. Sailfish selects apps using its own MIME database. |
| 007, 163, 184 | Preview a UTF-16 table with a long quoted record, change the decimal mark, create a TAB alias, and reopen after a grid edit. Check the encoding preview, BOM and line endings with TXT, TEXT and LOG. |
| 120, 146 | The RPM runs format, licence and engine checks. Confirm a bad password prompt, an unsupported input, a corrupt input and a write failure on the device. The publisher downloads and checks the public release assets. Finish the upgrade through Harpoon. |
| 137 | The jump regression exercises the same clamped offset for two adjacent destinations. On the Jolla, jump, change viewing mode, zoom, close and reopen. |
| 143, 152, 161, 162 | Rich fixtures cover A4 layout, headings, tables, links, charts, frozen panes, typed cells, formulas and active-sheet export. Reopen outputs independently. Check the guarded XLS save on a basic workbook and use a modern export for a workbook outside the verified subset. |
| 187, 188 | Check manual source syntax, diagnostics, outlines and JSON indentation. Reopen source files and verify that untouched text retains the original byte sequence. |
