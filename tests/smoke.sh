#!/usr/bin/env bash
set -euo pipefail

runtime=$1
render=$2
templates=$3
node=$4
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
cp "$templates/new/en-US/new.docx" source.docx
cp "$templates/new/en-US/new.xlsx" source.xlsx
cp "$fixtures/legacy.doc" source.doc
printf '%s\n' 'Local plain text fixture.' > source.txt
printf '%s\n' '{\rtf1\ansi Local RTF fixture.}' > source.rtf
printf '%s\n' 'Item,Value' 'Pencil,3' > source.csv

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
cp "$test_sources"/pdf-content*.js "$work/"

check() {
    local input=$1 edit=$2 output=$3 status
    local args=("$runtime" "$PWD/$input" "$PWD/image-$output" 1 "$PWD/$edit" "$PWD/$output")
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
check source.docx word.js source.odt
check source.odt word.js saved.odt
check source.doc word.js legacy.docx
check source.txt word.js saved.txt
check source.rtf word.js saved.rtf
check source.csv sheet.js saved.csv
check source.docx word.js source.pdf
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
