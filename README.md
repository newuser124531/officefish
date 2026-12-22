# OfficeFish

OfficeFish is an offline document editor for Sailfish OS. It combines a native
Silica interface with the Euro-Office editing engine. The RPM includes the
engine, editor assets, fonts and format converter. Editing requires no account
or server.

## Install

Download the ARM64 RPM, matching source archive and SHA-256 checksums
from [GitHub Releases](https://github.com/newuser124531/officefish/releases).
For Harpoon, add the OfficeFish GitHub repository as an app source. The build
targets Sailfish OS 5.2 on ARM64. See [DEVELOPMENT.md](DEVELOPMENT.md) for
building and installing from source.

## Sample files

Try OfficeFish with the Tideglass Field Week samples. The pack includes editable documents, workbooks, slides, PDFs and source files.

[Download all samples (ZIP)](https://raw.githubusercontent.com/newuser124531/officefish/main/samples/OfficeFish-Showcase.zip)

[Browse the individual files and screenshot guide](https://github.com/newuser124531/officefish/tree/main/samples/OfficeFish-Showcase)

## Open and edit

Open a file from **Recent files** or **Open file**. In compatible Sailfish
apps, choose **OfficeFish** from **Open with** or **Open in OfficeFish**
from **Share**. Files open in reading view. Tap **Edit** to type at the
cursor or edit a cell. Touch and hold to select, then drag the selection
handles. **Done** returns to reading. If changes are pending when you
leave, OfficeFish offers **Save**, **Discard** and **Cancel**.

| Format | Editing and saving |
| --- | --- |
| DOCX, ODT, RTF | Edit and format text in the original format. RTF supports a subset of Word formatting. |
| DOC | Edit the imported document and save it as DOCX. |
| XLSX, ODS, XLS | Edit data, formulas, formatting and sheets, then save in the original format. |
| CSV | Edit values in a single sheet and save as CSV. |
| PDF | Add, edit or remove notes, highlight text, or convert an eligible page to editable objects. Save changes to PDF. Page conversion can change fonts and layout. |
| TXT | Edit and save UTF-8 plain text. |
| PY, TEX | Edit UTF-8 source with syntax highlighting and diagnostics. |
| MD, MARKDOWN | Edit UTF-8 Markdown and switch between **Code** and **Formatted**. |

Use the navigation bar to choose **Scroll** or **Page**, enter a page
number or change zoom. Page numbers refer to document pages in PDF and
word-processing documents, and screenfuls in workbooks and source files.
In a workbook, swipe the sheet tabs or open the full sheet list. Tap another
cell while entering a formula to insert its address. Use **ƒx** to pick a
function.

Open **Format** for text and cell styling or **Tools** for actions such
as finding text, inserting content and managing sheets. Swipe down from
the panel heading to close it. For PDFs, use **Place note** or
**Note on selection**. Tap a note or open **PDF notes** to edit it.

The source editor accepts UTF-8 text. Diagnostics flag Python
syntax errors, unbalanced LaTeX delimiters and environments, and unclosed
Markdown fences. Tap a diagnostic to jump to its line. Markdown preview
renders locally and represents images by their alternative text.

Tap the filename to rename it. **Save** checks for changes on disk before
replacing the original. **Save a copy** creates a separate file beside the
original and preserves pending edits in the editor. **Share** sends a file
through Sailfish sharing. **Print** sends a print-ready PDF to an installed
Sailfish print target.

## Licence

OfficeFish source is licensed under GNU AGPL v3 only. See [LICENSE](LICENSE)
and [UPSTREAM.md](UPSTREAM.md) for dependency sources and licence notices.
