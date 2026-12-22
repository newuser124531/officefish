# Development

OfficeFish targets the Sailfish OS 5.2.0.15 ARM64 SDK and Qt 5.6.3. The
Sailfish Docker image must already be available locally. The build defaults to
the saved SDK image ID. Set `OFFICEFISH_SDK_IMAGE` to an installed image name
or ID to select it explicitly. The SDK image used for this release is
`ghcr.io/sailfishos-open/docker-sailfishos-builder-aarch64:5.2.0.15`.
Build dependencies come from the SDK’s configured repositories, and the first
build downloads the pinned inputs listed in [UPSTREAM.md](UPSTREAM.md).

## Build and install

Run these commands from an extracted source ZIP or a Git checkout.

```sh
bash scripts/build-on-mac.sh
```

The build writes the ARM64 RPM, the source archive used by rpmbuild and
`build.log` under `out/`. It can reuse
dependencies from previous OfficeFish builds in `~/Developer`.
The SDK build audits the pinned npm build dependencies and writes
`out/npm-audit.json`. It also runs format and engine checks during RPM packaging. Set
`OFFICEFISH_DEBUG_SMOKE=1` when invoking the build to collect an engine
backtrace if these checks crash.
If the office fidelity check fails, the build saves the generated test documents
in `out/office-fidelity-<version>-<release>.tar.gz` for inspection.

With Developer Mode and SSH enabled on the Jolla, set
`JOLLA_SSH_TARGET` to the phone’s SSH target in `defaultuser@host` form.

```sh
bash scripts/install-on-jolla.sh "$JOLLA_SSH_TARGET"
```

The script verifies the transferred RPM before upgrading the package. If a
separately installed OfficeFish Android companion still appears in Android
choosers after upgrading, uninstall that companion from the Jolla’s app
settings. Opening Android attachments through LinkFish is a separate
integration.

## Native integration

The desktop entry registers supported MIME types for **Open with** and
Sailfish sharing. A native caller can use the system file-opening mechanism
or send a local file URI to the following session D-Bus endpoint. The app
needs read access to that file.

| D-Bus field | Value |
| --- | --- |
| Service | `newuser124531.harbour-officefish` |
| Object | `/newuser124531/harbour_officefish` |
| Interface | `org.freedesktop.Application` |
| Method | `Open(as uris, a{sv} platform_data)` |

## Source layout

- `qml/` contains the Silica launcher, editor and document controls.
- `src/activation.cpp` handles incoming local files. `src/office.cpp` exposes
  document state and render tiles to QML. `src/documentworker.cpp` owns the
  editor engine on a worker thread and handles saves and conversion.
- `src/sourcefile.cpp` and `src/sourcestyler.cpp` handle source files and
  Markdown. Third-party parsers and their notices are in `third_party/`.
- `src/recovery.cpp` owns the private draft store. Each checkpoint writes
  the document before atomically updating its manifest. Recovery keeps the
  original file's fingerprint and excludes passwords from the manifest.
- `packaging/` defines the package and desktop integration. The RPM spec
  defines the release version, build checks and runtime dependencies.
- `scripts/` stages dependencies, builds the RPM and publishes releases.
  `tests/` contains format round-trip checks and PDF editing fixtures.

The worker serialises engine access and stages writes before committing
them. The UI receives state and images through queued signals. Both existing
file replacement and creation of a new copy take place on the destination
filesystem.

## Device checks

Install the 0.2.9 prerelease through Harpoon with
prereleases enabled. Open local samples in flight mode.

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
| PDF tools | Find text and follow an outline and an internal link. Try external link confirmation, zoom and rotation. Fill text, choice and checkbox fields. Draw, erase and undo ink. Place, move, resize and delete a signature. Reopen the saved file in a second reader. |
| Draft recovery | Edit each editor type, allow time for a checkpoint, terminate the app and reopen it. Restore a draft, save a copy and discard another draft. Change the original externally, then verify that restoring a draft cannot replace the changed file. |
| Source | Create and reopen JS, CSS, PY, TEX, JSON and Markdown. Edit a Makefile, a hidden ignore file and an extensionless Python script. Verify mixed line endings after saving, and reopen at the last caret and scroll position. Try regex captures, invalid patterns, replacement preview, replace all and undo. Verify Markdown preview and export in flight mode. |
| Word layout | Set a custom bullet, change list level and start numbering at 7. Insert odd and even section breaks and change column spacing. Set header and footer distances and restart page numbering in one section. Insert a page count. Follow footnotes and endnotes in both directions. Reopen DOCX and ODT and compare the results. |
| Style previews | Choose a Word table size on the grid and pick a style. Apply a cell style to a spreadsheet range, then save and reopen both documents. |
| Document formatting and comments | Change page setup, paragraph spacing, direction and indentation. Add a comment on selected text, edit it, reply, resolve and reopen it. Save a DOCX and inspect the reopened document. |
| Workbook tools | Merge and undo. Change alignment, text angle and cell style. Duplicate, reorder and colour tabs, then hide and show a tab. Check restored scroll and cell selection while switching sheets. Save and reopen in an independent reader. |
| 0.2.8 worksheets | Paste text with empty and numeric cells, then copy a workbook range and try values, formulas, formats and transpose. Drag fill and resize a header. Select a merged range with frozen rows and columns. Enter a malformed formula and correct it. Add a cell comment, reply, edit, resolve and reopen it in XLSX and ODS. |
| 0.2.8 PDF and reviews | Open `tests/fixtures/rotated-form.pdf`. Jump to the required field and the invalid numeric field in both reading modes. Correct the value, add a free-text box, change its font and reopen the file. Filter tracked changes by author and select, accept or reject a change. |
| 0.2.8 objects and source | Take portrait and landscape photos in a document, workbook and slide. Check orientation, aspect ratio and output in a second reader. Draw a connector between two shapes and move one shape. In a source file, toggle whitespace and guides, match brackets and use the physical keyboard shortcuts. |
| 0.2.9 keyboard regression | On Sailfish OS 5.2.0.23, open the R7-Documents blank DOCX from [forum post 31](https://forum.sailfishos.org/t/officefish-office-suite-and-document-editor-for-sailfish-os/38194/31). Test the English and German keyboards. Turn Shift off, type several lowercase letters, use Shift for a deliberate capital, then enter an accented character. Repeat in an OfficeFish-created ODT and reopen the saved files. |
| 0.2.9 create, paste and print | Copy several lines of email text, including a blank line and mixed-case words. Create an ODT. It opens for editing. Tap Paste, undo once and paste again. Use Print before saving, select SeaPrint with its share plugin installed, and confirm that the PDF and printed page include the pasted text. Save the ODT, reopen it and check the same content. Cancel a second print from the sharing sheet and check that the document remains editable. |
| Output | Reopen the generated PDF, PNG and HTML, share the generated file and send a PDF to an installed print target. |

Sailjail declares camera permission at launch. The camera starts when the user
opens Take a photo. The captured image is staged in a private temporary
directory and imported through the normal picture decoder.

Collect relevant logs using the Jolla’s SSH address. Review the output for
file paths or other private details before sharing it.

```sh
ssh "$JOLLA_SSH_TARGET" 'journalctl --user -b --no-pager | grep -Ei "harbour-officefish|officefish" | tail -80'
```

## Maintainer releases

For the public test release, run the following command from the
versioned source ZIP on the Mac. GitHub CLI must be signed in as the
repository owner.

```sh
bash scripts/prerelease-on-mac.sh
```

The script uses the existing ARM64 SDK, checks the source archive and RPM,
tags the exact built source and publishes a prerelease with the package,
source and SHA-256 manifest. It verifies the downloads after publishing.
The default branch is left at its existing revision.

The RPM build runs MIME registry, source and encoding, licence, and
Euro-Office smoke checks. The SDK runs the password and presentation checks
against the pinned engine. The local release scan checks source and RPM
paths, package headers and selected private metadata patterns. The device
checks above cover installed Sailfish and Harpoon behaviour.

## P0 acceptance checks

| Tracker items | Packaged verification and device checks |
| --- | --- |
| 001, 002, 109, 121 | Compare the desktop MIME declarations with the registry. Run the numbered extension fixtures and test duplicate opens, Save a copy and open, and protected input on the Jolla. An arbitrary custom suffix uses the in-app plain-text route. Sailfish selects apps using its own MIME database. |
| 007, 163, 184 | Preview a UTF-16 table with a long quoted record, change the decimal mark, create a TAB alias, and reopen after a grid edit. Check the encoding preview, BOM and line endings with TXT, TEXT and LOG. |
| 120, 146 | The RPM runs format, licence and engine checks. Confirm a bad password prompt, an unsupported input, a corrupt input and a write failure on the device. The publisher downloads and checks the public release assets. Finish the upgrade through Harpoon. |
| 137 | The jump regression exercises the same clamped offset for two adjacent destinations. On the Jolla, jump, change viewing mode, zoom, close and reopen. |
| 143, 152, 161, 162 | Rich fixtures cover A4 layout, headings, tables, links, charts, frozen panes, typed cells, formulas and active-sheet export. Reopen outputs independently. Check the guarded XLS save on a basic workbook and use a modern export for a workbook outside the verified subset. |
| 187, 188 | Check manual source syntax, diagnostics, outlines and JSON indentation. Reopen source files and verify that untouched text retains the original byte sequence. |
