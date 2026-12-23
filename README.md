# OfficeFish

OfficeFish is an offline document editor for Sailfish OS. It combines a native
Silica interface with the Euro-Office editing engine. The RPM includes the
engine, editor assets, fonts and format converter. Editing requires no account
or server.

## Install

Download the ARM64 RPM, matching source archive and SHA-256 checksums
from [GitHub Releases](https://github.com/newuser124531/officefish/releases).
For Harpoon, add the OfficeFish GitHub repository as an app source. Enable
prereleases in the app's Harpoon settings if you want to test a prerelease.
OfficeFish targets Sailfish OS 5.2 on ARM64.
See [DEVELOPMENT.md](DEVELOPMENT.md) for source builds and device checks.

## Interface language

Open **Language** from the library’s pull-down menu, choose a language or
**Follow system**, then restart OfficeFish. The 47 choices match AtlasFish
and DriveFish. The library and common controls are translated. Specialised
tools and messages use British English where a translation is unavailable.

## Open, create and edit

Open a file from **Recent files** or **Open file**. In compatible Sailfish
apps, choose **OfficeFish** from **Open with** or **Open in OfficeFish**
from **Share**. **Create document** creates a blank file in a folder you choose and opens
it for editing. In a word-processing document, **Paste** inserts plain text
from the clipboard.
The launcher menu offers **Open as text** for other decodable text files.

Documents open for reading. Tap **Edit** to type at the cursor or change a
cell. Touch and hold to select, then drag the selection handles. **Done**
returns to reading. When changes are pending, OfficeFish offers **Save**,
**Discard** and **Cancel**.

| Format | Workflows |
| --- | --- |
| DOCX, ODT, RTF | Create, edit and save. RTF keeps basic formatting. Export to DOCX or ODT for richer editing. |
| DOC | Read and edit an imported copy. Save as DOCX or export to ODT or PDF. |
| DOCM, DOTX, OTT | Open and edit, then save to a DOCX or ODT copy. |
| XLSX, ODS | Create workbooks, edit cells and formulas, and save in the original format. Export to XLSX, ODS, PDF or delimited text. |
| XLS | Read, edit and save legacy workbooks. OfficeFish checks the staged XLS round trip before replacing the original and offers XLSX or ODS for unsupported content. |
| XLSM, XLTX, OTS | Open and edit, then save to an XLSX or ODS copy. |
| CSV, TSV, TAB, PSV | Pick the delimiter, encoding and decimal mark in the import preview. Edit as a grid or as raw text. The preview shows complete sampled rows. A normal save keeps the selected dialect. |
| PPTX, ODP | Create and edit presentations. Organise slides, edit notes, present full-screen and export PDF handouts or a slide image. |
| PPT, PPS | Read legacy presentations and edit a copy saved as PPTX. |
| PPTM, PPSX, OTP | Open and edit, then save to a PPTX or ODP copy. |
| PDF | Resume reading, find text and use the outline, thumbnails and links. Edit supported fields, add notes, draw ink or a signature, and mark selected text. Password-protected PDFs open in reading view. Save a copy or export the complete PDF to keep its protection. |
| XPS, OXPS, DJVU, DJV | Read, browse the outline and follow links. Search and copy text where available. Export a visual PDF or PNG. |
| TXT, TEXT, LOG | Edit and find text, choose the encoding and switch line wrapping. |
| Markdown | Edit the source and switch between **Code** and **Formatted**. Export to HTML or PDF. |
| HTML | Switch between Code and Static preview. Preview and PDF output use basic document formatting and omit external resources, scripts and stylesheets. |
| CSS, JS, TS, Python, TeX, JSON, YAML, TOML, XML and configuration files | Edit source with local highlighting, selectable syntax and offline diagnostics for supported languages. Structured data files offer an outline. |

In **Create document**, choose **Start from an existing document** to reuse a
DOCX, ODT, XLSX, ODS, PPTX or ODP file. Give the copy a new filename and folder.

While editing DOCX, XLSX or PPTX, choose **Add document password** or
**Change document password** under document options. Save to apply it. Other options
include **Document details** and **Save a copy**, with a destination folder.
**Example documents** in the library menu opens locally installed samples.

From the options in a presentation, choose **Present from this slide** or
**Present from start**. Swipe to navigate and tap the slide to hide or restore
the controls. Choose **Export → Handout** for four slides per PDF sheet.

The full extension and MIME list is in [packaging/formats.tsv](packaging/formats.tsv).
**Custom text file** creates a UTF-8 file with an extension you choose.
An existing text file keeps its encoding and byte-order mark when saved.
Edits preserve line endings on unchanged text where they can be matched.
**Open as text** lets you choose another encoding. Source search supports
regular expressions, captured groups and a preview before replacing all.

For a formula, tap a cell to insert its address. Touch and hold, then drag
to insert a range. You can switch worksheet tabs while entering a formula
and pick a reference on another sheet. Confirm the formula to write it to
its original cell, or cancel to keep the original value.

Use **Document options** to export or print. **Print** prepares a PDF from
the current text and opens the Sailfish sharing sheet. Select **SeaPrint**
if its share plugin is installed. PDF export supports a full
document or a visual copy of a selected page range. A page or slide can
also be saved as PNG. **Share after export** shares the generated file.
**Save** checks whether the original changed on disk. **Save a copy**
writes a separate file beside the original and keeps your edits open.
**Recover drafts** in the library offers the latest available checkpoints.
You can restore a draft, save it to a new file, or discard it.

Diagnostics run locally for Python, JavaScript, TypeScript, TeX, Markdown,
JSON, JSON with comments, YAML, TOML, XML and common configuration files.
For large files the editor pauses syntax diagnostics. The file remains
editable. The **Indent JSON** action changes whitespace outside strings and preserves
key order, repeated keys and numeric literals in strict JSON.
Markdown preview can include PNG, JPEG and GIF images from the document's
folder. It skips remote images and HTML embedded in Markdown.

See the [version history](CHANGELOG.md) and
[numbered feature tracker](docs/OfficeFish-Feature-Tracker.md) for recent
changes, open work and acceptance checks.

## Licence

OfficeFish source is licensed under GNU AGPL v3 only. See [LICENSE](LICENSE)
and [UPSTREAM.md](UPSTREAM.md) for dependency sources and licence notices.
