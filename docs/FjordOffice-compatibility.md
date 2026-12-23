# FjordOffice 0.28 compatibility

The comparison covers the workflows implemented in FjordOffice 0.28.
The reference is its [README](https://github.com/fsilye/harbour-fjordoffice/blob/main/README.md)
and [device checklist](https://github.com/fsilye/harbour-fjordoffice/blob/main/docs/GJENSTAAR.md),
along with its editor and format registry.

| FjordOffice workflow | OfficeFish 0.2.13 |
| --- | --- |
| Open local documents, native chooser, recent files, restore position | Existing native open, share, recent-file and position workflows. |
| DOC/DOCX, ODF, RTF, TXT, CSV/TSV, XLS/XLSX and PPT/PPTX | Existing reader and editor routes. The editors support workbook and presentation editing as well as Word editing. |
| DOCM, DOTX, OTT, XLSM, XLTX, OTS, PPTM, PPSX and OTP | Open and edit a copy in the corresponding standard format. The source keeps its original format and any macro payload. |
| XPS, OpenXPS and DjVu | Native paginated reader, outline, links, thumbnails, text selection, copying and find. Text depends on the source file. |
| Font, paragraphs, lists, styles and format painter | Existing contextual tools, with active formatting values and undo. |
| Table grid, row/column operations, merge/split and table styles | Existing table tools and rendered style previews. |
| Picture picker, camera, wrapping, move, resize and original size | Existing placement and wrapping, joined by the original-size action for Word pictures. |
| Page setup, breaks, headers, footers, page numbers and watermark | Existing layout tools and a new text watermark action. |
| Find/replace above the document, headings, word counts and mobile reading | Inline find/replace and existing outline, statistics and reflow. |
| Footnotes, endnotes, contents and links | Existing reference tools. Word reader links and hidden heading bookmarks now route through the native viewer. |
| PDF markup, ink, text boxes, form filling, required fields and drawn signatures | Existing native PDF tools. Password-protected PDFs remain read-only. A full copy keeps the source bytes. Editing needs an engine path that preserves distinct passwords and document permissions. |
| Save, save a copy, export PDF and share | Existing export/share, plus folder selection for copies and an unchanged copy of a read-only file. |
| Password protection | Add or change the password for DOCX, XLSX and PPTX. The save path checks that the output is protected before publishing it. |
| Example documents, performance details and licences | Installed examples, open and tile timing, memory snapshot and offline licence notices. |
| Cancel an in-flight conversion | Cancel conversion from the document or export screen. The worker stops the child and discards staged output. Verify the workflow on the Jolla. |
| Read-only Nextcloud browsing with browser sign-in | Out of scope. OfficeFish uses local documents and works offline. |
| Localised UI | 47 choices matching AtlasFish and DriveFish, with localised library and common editor controls and British English fallback. |

Host checks cover format detection, fixed-layout text selection and search,
Word command bindings, QML with Silica stand-ins, language preference and
cancellation of a running child. The SDK smoke also exercises the engine
callback. Protected PDF editing and installed-device verification remain open.
