# FjordOffice 0.31 and OfficeFish

This comparison covers the published OfficeFish 0.2.16 prerelease and the
FjordOffice 0.31 source at commit `fefdf099`. The last column records
changes in the OfficeFish 0.2.17 source.

| Workflow | FjordOffice 0.31 | OfficeFish 0.2.16 | OfficeFish 0.2.17 |
| --- | --- | --- | --- |
| Remote files | Browse Nextcloud with browser sign-in. Save back with conflict choices, pending offline uploads, and a newer-version check. | Local files, local recovery, and checks for externally changed local files. | Same local workflows. |
| Excel templates | Accepts macro-enabled XLTM templates in the workbook editor. | The extension and conversion registry covers XLSX, XLSM, XLTX, OTS, and other sheet formats. XLTM needs a dedicated route and fixture. | Open. |
| Word editing | A grouped ribbon, photo and table commands, references, and common export formats. | Equivalent core workflows with a contextual ribbon and separate Format tools. | Tools groups the document commands. Format gathers Home controls, and the editing row has inline font size, styling, and undo/redo. |
| Word table and page tools | Drag a table grid, pick a style, and apply paper, margin, or page number presets. | These controls already exist. | Accessible in Tools or Format. |
| Spreadsheet entry | A cell bar above the keyboard, Enter advances down, and taps or drags supply formula references. | The same entry and reference actions, plus validation, named ranges, pivot creation, and common chart settings. | Tools and Format stay in the same position across editors. |
| Presentations | Slide layouts, ordering, text boxes, and tables. | The same core commands, plus themes, transitions, presenter notes, and a filmstrip. | Tools and Format remain the two main editor buttons. |
| PDF text and signing | Immediate typing in a new text box and a drawn signature with move and resize, listed for phone acceptance. | Both tools exist. Free-text focus can fail, and signature handles depend on the drawing selection. | PDF Tools offers text, signatures, shapes, and a two-point line. The arrow selects objects or editable fields and exposes their handles. |
| PDF form and page editing | Fill fields and indicate required ones. The roadmap still lists editing existing page content and organising pages. | Fill fields, edit eligible converted pages, and insert, delete, move, or rotate pages. | Supported fields can be moved, resized, and rotated in the editor. |
| PDF comments | Markup and annotations under the editing tools. | The first editing surface distributes commands across several rows. | Comments has one entry point for comments and markup. Tools has insertion, forms, and page commands. |

FjordOffice's 0.31 device checklist still has open tests for keyboard
behaviour, object movement, and document round trips. OfficeFish's
0.2.17 editing changes also need phone acceptance. Cross-editor
group transforms and geometry editing for other annotation subtypes
remain open.

[Reviewed FjordOffice source](https://github.com/fsilye/harbour-fjordoffice/tree/fefdf099d60831c9a52a91551ec484dfed4566cc) ·
[FjordOffice device checklist](https://github.com/fsilye/harbour-fjordoffice/blob/fefdf099d60831c9a52a91551ec484dfed4566cc/docs/GJENSTAAR.md) ·
[OfficeFish 0.2.16](https://github.com/newuser124531/officefish/tree/1e0dd29fb15fc8214cf7f9b288f41630ba0466d5)
