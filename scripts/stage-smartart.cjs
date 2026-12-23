'use strict';

const { existsSync, readFileSync, writeFileSync } = require('node:fs');
const { join } = require('node:path');

const [directory, output] = process.argv.slice(2);
const cache = readFileSync(join(directory, 'SmartArtCache.js'), 'utf8');
// Use the pinned SDK's mapping between editor types and packaged layout data.
const entries = [...cache.matchAll(/TypesToNameBinRelationShip\[Asc\.c_oAscSmartArtTypes\.(\w+)\]\s*=\s*"([\w-]+)";/g)]
    .filter(([, , name]) => existsSync(join(directory, 'SmartArtData', name + '.bin')))
    .map(([, type, name]) => ({
        type, name, label: name.replace(/_+/g, ' ').trim().replace(/Organization/g, 'Organisation')
    }));
if (!entries.length)
    throw new Error('No installed SmartArt layouts matched the pinned SDK.');
entries.sort((left, right) => left.label.localeCompare(right.label, 'en-GB'));
writeFileSync(output, JSON.stringify(entries));
