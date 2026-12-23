'use strict';

const fs = require('node:fs');
const path = require('node:path');
const { execFileSync } = require('node:child_process');

if (!process.argv[2])
    throw new Error('Pass the staged Euro-Office runtime directory.');

const runtime = path.resolve(process.argv[2]);
const themes = path.join(runtime, 'sdkjs/slide/themes');
const sources = path.join(themes, 'src');
const fonts = path.join(runtime, 'fonts');
const xml = value => value.replace(/[&<>"']/g, char =>
    ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&apos;' })[char]);

// Same converter task as the native wrapper's Document::PrepareThemes. Run it
// during packaging so the installed app can use the designs in a read-only runtime.
const layouts = fs.readdirSync(sources).filter(file => file.endsWith('.pptx')).sort();
if (!layouts.length)
    throw new Error('The pinned SDK did not stage any slide designs.');

for (const [index, file] of layouts.entries()) {
    const directory = path.join(themes, `theme${index + 1}`);
    const theme = path.join(directory, 'theme.bin');
    const config = path.join(directory, 'prepare.xml');
    fs.mkdirSync(directory, { recursive: true });
    const text = [
        '<?xml version="1.0" encoding="utf-8"?>',
        '<TaskQueueDataConvert>',
        `<m_sFileFrom>${xml(path.join(sources, file))}</m_sFileFrom>`,
        `<m_sFileTo>${xml(theme)}</m_sFileTo>`,
        '<m_nFormatTo>8192</m_nFormatTo>', // AVS_OFFICESTUDIO_FILE_CANVAS
        '<m_bDontSaveAdditional>true</m_bDontSaveAdditional>',
        `<m_sFontDir>${xml(fonts)}</m_sFontDir>`,
        `<m_sAllFontsPath>${xml(path.join(fonts, 'AllFonts.js'))}</m_sAllFontsPath>`,
        '</TaskQueueDataConvert>'
    ];
    fs.writeFileSync(config, text.join('\n'));
    try {
        execFileSync(path.join(runtime, 'x2t'), [config], { cwd: runtime, timeout: 180000 });
        if (!fs.statSync(theme).size)
            throw new Error(`The prepared slide design is empty: ${file}`);
    } finally {
        fs.rmSync(config, { force: true });
    }
}
fs.writeFileSync(path.join(runtime, 'slide-designs.json'), JSON.stringify(layouts.map(file => file.slice(0, -5))) + '\n');
