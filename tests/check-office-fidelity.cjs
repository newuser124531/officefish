'use strict';

const assert = require('node:assert/strict');
const { execFileSync } = require('node:child_process');
const { readFileSync } = require('node:fs');

function unzip(args) {
    return execFileSync('unzip', args, { encoding: 'utf8' });
}

function members(file) {
    return unzip(['-Z1', file]).split('\n').filter(Boolean);
}

function read(file, member) {
    return unzip(['-p', file, member]);
}

// DOCX style IDs are references. A converted Heading 1 can have a numeric ID.
function checkWordHeading(doc, styles) {
    const paragraphs = doc.matchAll(/<w:p(?:\s[^>]*)?(?<!\/)>([\s\S]*?)<\/w:p>/g);
    const heading = [...paragraphs].find(([, paragraph]) =>
        [...paragraph.matchAll(/<w:t(?:\s[^>]*)?>([^<]*)<\/w:t>/g)]
            .map(([, text]) => text).join('').includes('OfficeFish layout heading'));
    assert.ok(heading, 'fixture heading text is missing');

    const outline = /<w:outlineLvl\s[^>]*\bw:val="([0-9]+)"/;
    const properties = heading[1].match(/<w:pPr(?:\s[^>]*)?>([\s\S]*?)<\/w:pPr>/)?.[1] ?? '';
    const directLevel = properties.match(outline)?.[1];
    if (directLevel !== undefined) {
        assert.ok(Number(directLevel) <= 8, 'fixture paragraph has a body-text outline level');
        return;
    }

    const definitions = new Map();
    for (const [definition, attributes] of styles.matchAll(/<w:style\s([^>]*)>[\s\S]*?<\/w:style>/g)) {
        const id = attributes.match(/\bw:styleId="([^"]+)"/)?.[1];
        if (id && /\bw:type="paragraph"/.test(attributes))
            definitions.set(id, definition);
    }
    const originalId = properties.match(/<w:pStyle\s[^>]*\bw:val="([^"]+)"/)?.[1];
    const visited = new Set();
    for (let id = originalId; definitions.has(id) && !visited.has(id);) {
        visited.add(id);
        const definition = definitions.get(id);
        const level = definition.match(outline)?.[1];
        if (level !== undefined) {
            assert.ok(Number(level) <= 8, `paragraph style ${id} has a body-text outline level`);
            return;
        }
        if (/<w:name\s[^>]*\bw:val="heading\s*[1-9]"/i.test(definition))
            return;
        id = definition.match(/<w:basedOn\s[^>]*\bw:val="([^"]+)"/)?.[1];
    }
    assert.fail(`fixture paragraph has no heading style or outline level (style ${originalId ?? 'missing'})`);
}

const failures = [];
function verify(file, check) {
    try {
        check();
    } catch (error) {
        failures.push(`${file}: ${error.message.split('\n')[0]}`);
    }
}

for (const file of ['p0-saved.docx', 'p0-cross.docx']) {
    verify(file, () => {
        const doc = read(file, 'word/document.xml');
        checkWordHeading(doc, read(file, 'word/styles.xml'));
        assert.match(doc, /<(?:\w+:)?tbl[\s>]/, 'fixture table is missing');
        assert.match(doc, /OfficeFish table/, 'fixture table text is missing');
        assert.match(read(file, 'word/_rels/document.xml.rels'), /https:\/\/example.org\/officefish-fixture/,
            'fixture hyperlink is missing');
    });
}
for (const file of ['p0-saved.odt', 'p0-cross.odt']) {
    verify(file, () => {
        const doc = read(file, 'content.xml');
        assert.match(doc, /OfficeFish layout heading/, 'fixture heading text is missing');
        assert.match(doc, /<text:h\b|Heading_20_1|Heading1/, 'fixture heading structure is missing');
        assert.match(doc, /<table:table[\s>]/, 'fixture table is missing');
        assert.match(doc, /https:\/\/example.org\/officefish-fixture/, 'fixture hyperlink is missing');
        assert.match(read(file, 'styles.xml'), /(?:21(?:\.0*)?cm|210(?:\.0*)?mm|8\.26[0-9]*in)/, 'A4 page width is missing');
    });
}
verify('p0-layout.pdf', () => {
    assert.equal(readFileSync('p0-layout.pdf').subarray(0, 5).toString('ascii'), '%PDF-', 'PDF signature is missing');
});

const xlsx = 'p0-saved.xlsx';
verify(xlsx, () => {
    const sheet = read(xlsx, 'xl/worksheets/sheet1.xml');
    assert.match(sheet, /<(?:\w+:)?pane\b[^>]*state="frozen"/, 'frozen panes are missing');
    assert.match(sheet, /<[^>]*\br="C2"[^>]*\bt="b"/, 'cell C2 lost its boolean type');
    assert.match(read(xlsx, 'xl/workbook.xml'), /name="Output data"/, 'Output data sheet is missing');
    assert.ok(members(xlsx).some(name => /^xl\/charts\/chart[0-9]+\.xml$/.test(name)), 'fixture chart is missing');
});

for (const file of ['p0-saved.ods', 'p0-cross.ods']) {
    verify(file, () => {
        const xml = read(file, 'content.xml');
        assert.match(xml, /table:name="Output data"/, 'Output data sheet is missing');
        assert.match(xml, /table:formula="[^"]*Input data/, 'cross-sheet formula is missing');
        assert.match(xml, /office:value-type="boolean"/, 'boolean cells lost their type');
        assert.match(xml, /office:value-type="date"/, 'date cells lost their type');
        assert.match(read(file, 'settings.xml'), /(?:Horizontal|Vertical)SplitPosition/, 'frozen panes are missing');
        const charts = members(file).filter(name => /^Object[^/]+\/content\.xml$/.test(name));
        assert.ok(charts.some(name => /<chart:chart[\s>]/.test(read(file, name))), 'fixture chart is missing');
    });
}
for (const file of ['p0-selected.csv', 'p0-selected-from-ods.csv']) {
    verify(file, () => {
        const text = readFileSync(file, 'utf8');
        assert.match(text, /EXPORT-THIS-SHEET/, 'active sheet data is missing');
        assert.doesNotMatch(text, /Harbour/, 'data from the other sheet was exported');
    });
}
if (failures.length) {
    console.error(failures.join('\n'));
    process.exitCode = 1;
} else {
    console.log('P0 office fixtures kept page layout, headings, tables, links, charts, cell types, formula and sheet data.');
}
