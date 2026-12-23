# Compatibility

OfficeFish targets Sailfish OS 5.2 on ARM64. The table describes the
supported editing and output paths.

| Format | Workflows |
| --- | --- |
| DOCX, ODT, RTF | Create, edit and save. Export Word documents to DOCX, ODT, RTF, TXT or PDF. RTF and TXT export retain the formatting supported by each format. |
| DOC | Read and edit an imported copy. Save as DOCX or export to ODT or PDF. |
| DOCM, DOTX, OTT, FODT | Import and edit, then save a standard DOCX or ODT copy. |
| XLSX, ODS | Create workbooks, edit cells and formulas, and save in the original format. XLSX is the reference format for advanced tables, pivot tables, and validation rules. ODS interoperability for these features needs separate testing. |
| XLS | Read, edit and save legacy workbooks. OfficeFish checks the staged XLS round trip before replacing the original and offers XLSX or ODS for unsupported content. |
| XLSM, XLTX, OTS, XLSB, FODS | Import and edit, then save a standard XLSX or ODS copy. |
| CSV, TSV, TAB, PSV | Pick the delimiter, encoding and decimal mark in the import preview. Edit as a grid or as raw text. The preview shows complete sampled rows. A normal save keeps the selected dialect. |
| PPTX, ODP | Create and edit presentations. Add tables, choose layouts and designs, edit notes, and set transitions. PPTX is the reference format for theme and transition round trips. |
| PPT, PPS | Read legacy presentations and edit a copy saved as PPTX. |
| PPTM, PPSX, OTP, FODP | Import and edit, then save a standard PPTX or ODP copy. |
| PDF | Resume reading, find text and use the outline, thumbnails and links. Fill fields, add notes or text boxes, draw ink or a signature, insert pictures and shapes, and organise pages. Convert supported page content for editing. Password-protected PDFs open in reading view. Save a copy or export the complete PDF to keep its protection. |
| XPS, OXPS, DJVU, DJV | Read, browse the outline and follow links. Search and copy text where available. Export a visual PDF or PNG. |
| TXT, TEXT, LOG | Edit and find text, choose the encoding and switch line wrapping. |
| Markdown | Edit the source and switch between **Code** and **Formatted**. Export to HTML or PDF. |
| HTML | Switch between Code and Static preview. Preview and PDF output use basic document formatting and omit external resources, scripts and stylesheets. |
| CSS, JS, TS, Python, TeX, JSON, YAML, TOML, XML and configuration files | Edit source with local highlighting, selectable syntax and offline diagnostics for supported languages. Structured data files offer an outline. |

For OOXML macro, template and slideshow variants, save edits to the supported
copy format shown above. Password-protected PDFs open for reading. Export a
complete PDF copy to keep its original file protection.

The [format registry](../packaging/formats.tsv) lists extensions, MIME types
and routes. See the [FjordOffice comparison](FjordOffice-compatibility.md) and
[numbered feature tracker](OfficeFish-Feature-Tracker.md) for work in progress.
