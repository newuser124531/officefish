#!/usr/bin/env bash
set -euo pipefail

runtime=$1
render=$2
templates=$3
node=$4
engine_converter_check=${5:-}
if [[ ! -x "$runtime/x2t" ]]; then
    printf 'OfficeFish converter is missing or not executable: %s\n' "$runtime/x2t" >&2
    exit 1
fi
fixtures=$(cd "$(dirname "${BASH_SOURCE[0]}")/fixtures" && pwd)
test_sources=$(dirname "$fixtures")
work=$(mktemp -d "$PWD/officefish-smoke.XXXXXX")
trap 'rm -rf "$work"' EXIT
export LD_LIBRARY_PATH="$runtime:$(dirname "$render")${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
export LC_ALL=C.UTF-8

cd "$work"
cp "$templates/new/en-GB/new.docx" source.docx
cp "$templates/new/en-GB/new.xlsx" source.xlsx
if [[ -n "$engine_converter_check" ]]; then
    "$engine_converter_check" "$runtime" "$PWD/source.docx"
fi
cp "$fixtures/legacy.doc" source.doc
printf '%s\n' 'Local plain text fixture.' > source.txt
printf '%s\n' '{\rtf1\ansi Local RTF fixture.}' > source.rtf
printf '%s\n' 'Item,Value' 'Pencil,3' > source.csv

# Exercise the same pinned native readers that back the XPS and DjVu viewer.
for reader in format-sample.xps outline-sample.djvu; do
    mkdir -p "$PWD/check-$reader"
    EO_TEXT=0 "$render" "$runtime" "$fixtures/$reader" "$PWD/check-$reader" 0.5
    test -s "$PWD/check-$reader/page1.png"
done
for variant in docm dotx ott xlsm xltx ots pptm ppsx otp; do
    mkdir -p "$PWD/check-$variant"
    "$render" "$runtime" "$fixtures/format-sample.$variant" "$PWD/check-$variant" 0.5
    test -s "$PWD/check-$variant/page1.png"
done

printf '%s\n' 'eoEngine.enterText("OfficeFish round trip");' > word.js
printf '%s\n' 'eoEngine.selectCells(0,0,0,0); eoEngine.setCellText("OfficeFish round trip"); eoEngine.selectCells(1,0,1,0); eoEngine.setCellText("=1+2");' > sheet.js
printf '%s\n' 'eoEngine.selectCells(0,1,0,1); eoEngine.setCellText("OfficeFish XLS round trip");' > legacy-sheet.js
printf '%s\n' 'eoEngine.getState();' > reopen-sheet.js
cat > sheet-tabs.js <<'JS'
eoEngine.renameSheet("Field data");
eoEngine.addSheet("Summary");
eoEngine.setActiveSheet(0);
eoEngine.getState();
JS
cat "$test_sources/../src/pdf-notes.js" > pdf.js
cat >> pdf.js <<'JS'
eoEngine.setCommentUser("officefish", "OfficeFish");
eoEngine.officeFishAddNote("OfficeFish PDF note", 0, 30, 40);
eoEngine.getComments();
JS
cat "$test_sources/../src/pdf-notes.js" > pdf-note-edit.js
cat >> pdf-note-edit.js <<'JS'
(function () {
    const before = JSON.parse(eoEngine.getComments()).find(note => note.text === "OfficeFish PDF note");
    if (!before)
        throw new Error("The original note did not reopen.");
    eoEngine.officeFishEditNote(before.id, "OfficeFish note edited");
    const after = JSON.parse(eoEngine.getComments()).find(note => note.id === before.id);
    if (!after || before.page !== after.page || before.x !== after.x || before.y !== after.y)
        throw new Error("Editing the note changed the original anchor.");
    return after.text;
})();
JS
cat "$test_sources/../src/pdf-notes.js" > pdf-note-delete.js
cat >> pdf-note-delete.js <<'JS'
(function () {
    const edited = JSON.parse(eoEngine.getComments()).find(note => note.text === "OfficeFish note edited");
    if (!edited)
        throw new Error("The edit did not persist.");
    eoEngine.officeFishDeleteNote(edited.id);
    return "OfficeFish note deleted";
})();
JS
cat > pdf-note-reopen.js <<'JS'
(function () {
    if (JSON.parse(eoEngine.getComments()).length)
        throw new Error("The deleted note was still present after reopening.");
    return "OfficeFish note deletion reopened";
})();
JS
cat > pdf-text-box.js <<'JS'
(function () {
    eoEngine.addFreeText(0, 95, 90);
    if (!JSON.parse(eoEngine.getState()).pdf.typing)
        throw new Error("The new PDF text box did not take the text cursor.");
    eoEngine.enterText("OfficeFish text box");
    if (!JSON.parse(eoEngine.getState()).modified)
        throw new Error("The PDF editor did not record the text box.");
    return "OfficeFish PDF text box active";
})();
JS
cat > pdf-shape.js <<'JS'
(function () {
    eoEngine.setCurrentPage(0);
    eoEngine.insertShape("rect");
    var frame = JSON.parse(eoEngine.getState()).drawings[0];
    if (!frame)
        throw new Error("The inserted rectangle has no selection.");
    var point = frame.points;
    var x = (point[0] + point[4]) / 2, y = (point[1] + point[5]) / 2;
    eoEngine.pdfSelectObject(0, x, y);
    eoEngine.setShapeFill("2288CC");
    var colour = JSON.parse(eoEngine.drawingColors());
    if (!colour || colour.fill !== "2288CC")
        throw new Error("The PDF rectangle fill did not change.");
    eoEngine.pdfTransformObject(0, x, y, x + 4, y + 6, "move", false);
    var moved = JSON.parse(eoEngine.getState()).drawings[0];
    if (!moved || Math.abs(moved.points[0] - point[0] - 4) > 0.5 ||
            Math.abs(moved.points[1] - point[1] - 6) > 0.5)
        throw new Error("The selected PDF rectangle did not move.");
    return "OfficeFish PDF rectangle edited";
})();
JS
cp "$test_sources"/pdf-content*.js "$work/"

check() {
    local input=$1 edit=$2 output=$3 status
    if [[ "$edit" != /* ]]; then
        edit="$PWD/$edit"
    fi
    if [[ ! -f "$edit" || ! -r "$edit" ]]; then
        printf 'OfficeFish smoke test script is missing or unreadable: %s\n' "$edit" >&2
        return 1
    fi
    local args=("$runtime" "$PWD/$input" "$PWD/image-$output" 1 "$edit" "$PWD/$output")
    "$render" "${args[@]}" || {
        status=$?
        printf 'OfficeFish smoke test failed for %s (exit %s)\n' "$input" "$status" >&2
        if [[ ${OFFICEFISH_DEBUG_SMOKE:-0} == 1 && $status -eq 139 ]]; then
            {
                printf '\n=== OfficeFish engine backtrace ===\n'
                uname -m
                getconf PAGESIZE || :
                env -u LD_LIBRARY_PATH DEBUGINFOD_URLS= gdb -nx -batch \
                    -ex "set environment LD_LIBRARY_PATH $LD_LIBRARY_PATH" \
                    -ex 'set disable-randomization off' \
                    -ex run -ex 'thread apply all backtrace 40' -ex 'info sharedlibrary' \
                    --args "$render" "${args[@]}" || :
                printf '=== End OfficeFish engine backtrace ===\n'
            } >&2
        fi
        return "$status"
    }
    test -s "$output"
}

check source.docx word.js saved.docx
check source.docx word.js saved.rtf
check source.docx word.js exported-word.txt
grep -Fq 'OfficeFish round trip' exported-word.txt
cat "$test_sources/../src/word-tools.js" > watermark.js
printf '%s\n' 'eoEngine.setWordWatermark("OfficeFish draft");' >> watermark.js
check source.docx watermark.js watermarked.docx
cat "$test_sources/../src/word-tools.js" > watermark-reopen.js
printf '%s\n' 'eoEngine.wordWatermark();' >> watermark-reopen.js
"$render" "$runtime" "$PWD/watermarked.docx" "$PWD/watermark-reopened" 0.5 "$PWD/watermark-reopen.js" > watermark.log
grep -Fq '"text":"OfficeFish draft"' watermark.log
check source.docx word.js source.odt
check source.odt word.js saved.odt
# Start from the same blank template that Create document uses.
cp "$test_sources/../packaging/templates/blank.odt" new-print.odt
cat > paste-document.js <<'JS'
(function () {
    function text() {
        return JSON.parse(eoEngine.textBlocks(0)).map(block => block.text).join("\n");
    }
    const original = text();
    const clipboard = "Email excerpt: Mixed case and Grüße.\n\nPrintable second line.";
    eoEngine.pasteDocumentText(clipboard);
    const pasted = text();
    if (!pasted.includes("Mixed case and Grüße.") || !pasted.includes("Printable second line."))
        throw Error("Plain-text paste lost letter case, Unicode or the second paragraph.");
    eoEngine.undo();
    if (text() !== original)
        throw Error("Undo did not restore the blank document after one paste.");
    eoEngine.pasteDocumentText(clipboard);
    return "New ODT clipboard text checked";
})();
JS
cat > print-reopen.js <<'JS'
(function () {
    for (const phrase of ["Mixed case", "Printable second line"]) {
        eoEngine.find(phrase, true, false, true);
        if (!(JSON.parse(eoEngine.getState()).search || {}).count)
            throw Error("The PDF is missing printable text: " + phrase);
        eoEngine.endFind();
    }
    return "Printed clipboard text reopened";
})();
JS
check new-print.odt paste-document.js new-print.pdf | tee new-print.log
grep -Fq 'New ODT clipboard text checked' new-print.log
check new-print.pdf print-reopen.js new-print-reopened.pdf | tee new-print-reopened.log
grep -Fq 'Printed clipboard text reopened' new-print-reopened.log
cat > word-controls.js <<'JS'
(function () {
    eoEngine.setLetterSpacing(0.25);
    eoEngine.setLeftIndent(4);
    eoEngine.setRightIndent(5);
    eoEngine.enterText("OfficeFish comment anchor");
    eoEngine.setCommentUser("officefish", "OfficeFish");
    eoEngine.addComment("Original text");
    const comment = JSON.parse(eoEngine.getComments()).find(item => item.text === "Original text");
    if (!comment) throw new Error("Comment was not created");
    eoEngine.editComment(comment.id, "Edited comment");
    eoEngine.replyComment(comment.id, "Reply text");
    eoEngine.resolveComment(comment.id, true);
    return "OfficeFish document controls applied";
})();
JS
cat > word-controls-reopen.js <<'JS'
(function () {
    const comment = JSON.parse(eoEngine.getComments()).find(item => item.text === "Edited comment");
    if (!comment || !comment.solved || !comment.replies.some(item => item.text === "Reply text"))
        throw new Error("Comment thread did not survive reopening");
    return "OfficeFish comment thread reopened";
})();
JS
check source.docx word-controls.js word-controls.docx | tee word-controls.log
grep -Fq 'OfficeFish document controls applied' word-controls.log
check word-controls.docx word-controls-reopen.js word-controls-copy.docx | tee word-controls-reopen.log
grep -Fq 'OfficeFish comment thread reopened' word-controls-reopen.log
check source.doc word.js legacy.docx
check source.txt word.js saved.txt
check source.rtf word.js saved.rtf
check source.csv sheet.js saved.csv
cat > merge-controls.js <<'JS'
(function () {
    eoEngine.selectCells(0, 0, 0, 0);
    eoEngine.setCellText("4");
    eoEngine.selectCells(1, 0, 1, 0);
    eoEngine.setCellText("5");
    eoEngine.selectCells(0, 0, 1, 0);
    const result = JSON.parse(eoEngine.mergeCheck());
    if (!result.valid || !result.losesData) throw new Error("Merge check missed an occupied cell");
    eoEngine.setMerge(true);
    return "OfficeFish cells merged";
})();
JS
check source.xlsx merge-controls.js merged.xlsx | tee merge-controls.log
grep -Fq 'OfficeFish cells merged' merge-controls.log
unzip -p merged.xlsx xl/worksheets/sheet1.xml > merged-sheet.xml
grep -Fq 'ref="A1:B1"' merged-sheet.xml
check source.docx word.js source.pdf
check source.pdf pdf-text-box.js text-box.pdf | tee pdf-text-box.log
grep -Fq 'OfficeFish PDF text box active' pdf-text-box.log
check source.pdf pdf-shape.js pdf-shape-edited.pdf | tee pdf-shape.log
grep -Fq 'OfficeFish PDF rectangle edited' pdf-shape.log
check source.pdf "$test_sources/pdf-page-layout.js" organised.pdf | tee organised.log
grep -Fq 'PDF page layout edited' organised.log
check organised.pdf "$test_sources/pdf-page-layout-reopen.js" organised-copy.pdf | tee organised-reopen.log
grep -Fq 'PDF page layout reopened' organised-reopen.log
check source.pdf pdf.js saved.pdf | tee pdf.log
grep -Fq 'OfficeFish PDF note' pdf.log
check saved.pdf pdf-note-edit.js note-edited.pdf | tee pdf-note-edit.log
grep -Fq 'OfficeFish note edited' pdf-note-edit.log
check note-edited.pdf pdf-note-delete.js note-deleted.pdf | tee pdf-note-delete.log
grep -Fq 'OfficeFish note deleted' pdf-note-delete.log
check note-deleted.pdf pdf-note-reopen.js note-reopened.pdf | tee pdf-note-reopen.log
grep -Fq 'OfficeFish note deletion reopened' pdf-note-reopen.log
check source.pdf pdf-content.js edited-page.pdf | tee pdf-edit.log
grep -Fq 'OfficeFish page content edited' pdf-edit.log
check edited-page.pdf pdf-content-reopen.js reopened-page.pdf | tee pdf-reopen.log
grep -Fq 'OfficeFish page content reopened' pdf-reopen.log
check source.xlsx sheet.js saved.xlsx
check saved.xlsx sheet-tabs.js named-tabs.xlsx
check source.xlsx sheet.js source.ods
check source.ods sheet.js saved.ods
"$runtime/x2t" "$PWD/saved.xlsx" "$PWD/source.xls" "$runtime/bundled-fonts"
check source.xls legacy-sheet.js legacy-workbook.xlsx
"$runtime/x2t" "$PWD/legacy-workbook.xlsx" "$PWD/saved.xls" "$runtime/bundled-fonts"
check saved.xls reopen-sheet.js checked-xls.xlsx

"$node" - <<'JS'
'use strict';

const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { readFileSync } = require('node:fs');

function unzip(args) {
    return execFileSync('unzip', args, { encoding: 'utf8' });
}

function contains(path, entryPattern, marker) {
    const entries = unzip(['-Z1', path]).split('\n').filter(name => entryPattern.test(name));
    assert.ok(entries.length, `${path} has no matching XML entries`);
    assert.ok(entries.some(name => unzip(['-p', path, name]).includes(marker)),
              `${path} is missing ${marker}`);
}

const documentXml = /^word\/document\.xml$/;
const contentXml = /^content\.xml$/;
const spreadsheetXml = /^xl\/(sharedStrings\.xml|worksheets\/[^/]+\.xml)$/;
const marker = 'OfficeFish round trip';
contains('saved.docx', documentXml, marker);
contains('legacy.docx', documentXml, marker);
contains('legacy.docx', documentXml, 'legacy Word fixture');
contains('saved.odt', contentXml, marker);
contains('saved.ods', contentXml, marker);
contains('saved.xlsx', spreadsheetXml, marker);
contains('named-tabs.xlsx', /^xl\/workbook\.xml$/, 'name="Field data"');
contains('named-tabs.xlsx', /^xl\/workbook\.xml$/, 'name="Summary"');
contains('checked-xls.xlsx', spreadsheetXml, 'OfficeFish XLS round trip');

const sheet = unzip(['-p', 'saved.xlsx', 'xl/worksheets/sheet1.xml']);
assert.match(sheet, /<(?:[\w.-]+:)?f(?:\s[^>]*)?>1\+2<\/(?:[\w.-]+:)?f>/,
             'saved.xlsx is missing the saved formula');
assert.equal(readFileSync('saved.xls').subarray(0, 8).toString('hex'), 'd0cf11e0a1b11ae1');
assert.ok(readFileSync('saved.txt', 'utf8').includes(marker));
assert.ok(readFileSync('saved.rtf', 'utf8').startsWith('{\\rtf'));
assert.ok(readFileSync('saved.csv', 'utf8').includes(marker));
const pdf = readFileSync('saved.pdf');
assert.equal(pdf.subarray(0, 5).toString('ascii'), '%PDF-');
assert.ok(!pdf.equals(readFileSync('source.pdf')), 'saved.pdf lacks the annotation update');
console.log('OfficeFish engine round trips passed.');
JS

# Presentation view and PDF export use the same pinned engine as the app.
cp "$fixtures/slide-deck.pptx" slide-deck.pptx
cp "$fixtures/slide-deck.odp" slide-deck.odp
cp "$fixtures/slide-deck.ppt" slide-deck.ppt
cat > slides.js <<'JS'
(function () {
    const slides = JSON.parse(eoEngine.getSlides());
    if (slides.length < 2)
        throw new Error("The presentation must open with multiple slides.");
    return "Slide metadata read";
})();
JS
check slide-deck.pptx slides.js slides-pptx.pdf | tee slide-pptx.log
grep -Fq 'Slide metadata read' slide-pptx.log
check slide-deck.odp slides.js slides-odp.pdf | tee slide-odp.log
grep -Fq 'Slide metadata read' slide-odp.log
check slide-deck.ppt slides.js slides-ppt.pdf | tee slide-ppt.log
grep -Fq 'Slide metadata read' slide-ppt.log

# Check that the edit paths survive saving and reopening a PPTX.
cat > edit-slides.js <<'JS'
(function () {
    const slides = JSON.parse(eoEngine.getSlides());
    eoEngine.gotoSlide(0);
    eoEngine.duplicateSlide();
    eoEngine.setNotes("OfficeFish speaker note");
    eoEngine.hideSlide(true);
    eoEngine.moveSlide(0);
    const edited = JSON.parse(eoEngine.getSlides());
    if (edited.length !== slides.length + 1 || !edited[0].hidden ||
            edited[0].notes !== "OfficeFish speaker note")
        throw new Error("Slide editing did not update slides and notes.");
    return "Slide edits applied";
})();
JS
check slide-deck.pptx edit-slides.js edited-deck.pptx | tee slide-edit.log
grep -Fq 'Slide edits applied' slide-edit.log
cat > reopen-edited-slides.js <<'JS'
(function () {
    const edited = JSON.parse(eoEngine.getSlides());
    if (!edited[0].hidden || edited[0].notes !== "OfficeFish speaker note")
        throw new Error("Slide edits did not persist.");
    return "Slide edits reopened";
})();
JS
check edited-deck.pptx reopen-edited-slides.js edited-deck.pdf | tee slide-reopen.log
grep -Fq 'Slide edits reopened' slide-reopen.log

# Native commands used by the slide and workbook panels.
check slide-deck.pptx "$test_sources/slide-offline-tools.js" slide-offline.pptx | tee slide-offline.log
grep -Fq 'Slide offline tools checked' slide-offline.log
unzip -p slide-offline.pptx ppt/slides/slide1.xml > slide-offline.xml
grep -q '<a:tbl[ >]' slide-offline.xml
check source.xlsx "$test_sources/sheet-offline-tools.js" sheet-offline.xlsx | tee sheet-offline.log
grep -Fq 'Workbook offline tools checked' sheet-offline.log
unzip -p sheet-offline.xlsx xl/worksheets/sheet1.xml > sheet-offline.xml
unzip -p sheet-offline.xlsx xl/workbook.xml > workbook-offline.xml
# The converter writes the numeric rule as an Office 2010 extension.
# Accept either serialisation of the individual rule, excluding the wrapper.
if ! grep -Eq '<(x14:)?dataValidation([[:space:]]|>)' sheet-offline.xml; then
    printf '%s\n' 'The validation rule is missing from the saved worksheet.' >&2
    exit 1
fi
if ! grep -Fq 'name="TestAmounts"' workbook-offline.xml; then
    printf '%s\n' 'The TestAmounts named range is missing from the saved workbook.' >&2
    exit 1
fi
printf '%s\n' 'Saved worksheet validation and workbook name checked.'

# Check missing, invalid and correct passwords on representative formats.
password=officefish-fixture
cp "$fixtures/protected.pdf" locked.pdf
EO_SAVE_PASSWORD=$password check source.docx word.js locked.docx
EO_SAVE_PASSWORD=$password check source.xlsx sheet.js locked.xlsx
EO_SAVE_PASSWORD=$password check slide-deck.pptx slides.js locked.pptx
for format in docx xlsx pptx pdf; do
    printf '\nChecking %s with missing, wrong and correct passwords.\n' "$format"
    sha256sum "locked.$format" > "password-$format.sha256"
    for attempt in missing wrong; do
        supplied=
        [[ $attempt != wrong ]] || supplied=wrong-fixture-password
        if EO_PASSWORD=$supplied "$render" "$runtime" "$PWD/locked.$format" \
                "$PWD/password-$format-$attempt" 0.6 > "password-$format-$attempt.log" 2>&1; then
            printf '%s unexpectedly opened with a %s password\n' "$format" "$attempt" >&2
            exit 1
        fi
        if ! grep -Fq 'needs a password' "password-$format-$attempt.log"; then
            printf '%s did not report a password error for the %s password test.\n' "$format" "$attempt" >&2
            cat "password-$format-$attempt.log" >&2
            exit 1
        fi
    done
    EO_PASSWORD=$password "$render" "$runtime" "$PWD/locked.$format" "$PWD/unlocked-$format" 0.6
    test -s "$PWD/unlocked-$format/page1.png"
    sha256sum -c "password-$format.sha256"
done

# A reference selected on another sheet must still be written to the owning cell.
cat > cross-sheet.js <<'JS'
eoEngine.renameSheet("Input data");
eoEngine.selectCells(0, 0, 0, 0);
eoEngine.setCellText("4");
eoEngine.selectCells(0, 1, 0, 1);
eoEngine.setCellText("5");
eoEngine.addSheet("Results");
eoEngine.setActiveSheet(1);
eoEngine.selectCells(1, 1, 1, 1);
eoEngine.setCellText("=SUM('Input data'!A1:A2)");
eoEngine.getState();
JS
check source.xlsx cross-sheet.js cross-sheet.xlsx
check cross-sheet.xlsx reopen-sheet.js cross-sheet.ods
"$node" - <<'JS'
const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const sheet = execFileSync('unzip', ['-p', 'cross-sheet.xlsx', 'xl/worksheets/sheet2.xml'], { encoding: 'utf8' });
assert.match(sheet, /SUM\((?:'|&apos;)?Input data(?:'|&apos;)?!A1:A2\)/, 'cross-sheet formula missing');
const ods = execFileSync('unzip', ['-p', 'cross-sheet.ods', 'content.xml'], { encoding: 'utf8' });
assert.match(ods, /table:formula="[^"]*SUM\(/, 'cross-sheet formula missing from ODS');
JS

cp "$fixtures/rotated-form.pdf" rotated-form.pdf
check rotated-form.pdf "$test_sources/pdf-form-navigation.js" rotated-copy.pdf 2>&1 | tee rotated-form.log
grep -Fq 'Rotated PDF fields and annotations checked' rotated-form.log
if grep -Fq 'pdf: drawing ' rotated-form.log; then
    printf '%s\n' 'The rotated PDF form reported a drawing error.' >&2
    exit 1
fi

# Use independent OOXML/ODF fixtures for structure and presentation fidelity.
cp "$fixtures/p0-layout.docx" p0-layout.docx
cp "$fixtures/p0-layout.odt" p0-layout.odt
cp "$fixtures/p0-workbook.xlsx" p0-workbook.xlsx
cp "$fixtures/p0-workbook.ods" p0-workbook.ods
cat > p0-freeze.js <<'JS'
eoEngine.setActiveSheet(0);
eoEngine.freezePanes(1, 1);
eoEngine.getState();
JS
cat > p0-active-sheet.js <<'JS'
eoEngine.setActiveSheet(1);
eoEngine.getState();
JS
check p0-layout.docx word.js p0-saved.docx
check p0-layout.odt word.js p0-saved.odt
check p0-layout.docx word.js p0-cross.odt
check p0-layout.odt word.js p0-cross.docx
check p0-saved.odt word.js p0-layout.pdf
check p0-workbook.xlsx p0-freeze.js p0-saved.xlsx
check p0-workbook.ods p0-freeze.js p0-saved.ods
check p0-workbook.xlsx p0-freeze.js p0-cross.ods
check p0-workbook.xlsx p0-active-sheet.js p0-selected.csv
check p0-workbook.ods p0-active-sheet.js p0-selected-from-ods.csv

if ! "$node" "$test_sources/check-office-fidelity.cjs"; then
    # Keep only the generated test documents so a failed check can be inspected
    # after the disposable SDK removes its working directory.
    if [[ -n ${OFFICEFISH_FIDELITY_OUTPUT:-} ]]; then
        tar -czf "$OFFICEFISH_FIDELITY_OUTPUT" \
            p0-saved.docx p0-cross.docx p0-saved.odt p0-cross.odt p0-layout.pdf \
            p0-saved.xlsx p0-saved.ods p0-cross.ods p0-selected.csv p0-selected-from-ods.csv
        printf 'Saved fidelity fixtures to %s\n' "$OFFICEFISH_FIDELITY_OUTPUT" >&2
    fi
    exit 1
fi
