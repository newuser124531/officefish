'use strict';

const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');

const [root, archiveListing, payloadListing, rpmHeader, version, release] = process.argv.slice(2);
const source = fs.readFileSync(archiveListing, 'utf8').trimEnd().split('\n');
const payload = fs.readFileSync(payloadListing, 'utf8').trimEnd().split('\n');
const header = fs.readFileSync(rpmHeader, 'utf8').trimEnd().split('\n');

assert.deepEqual(header, [
    'harbour-officefish', version, release, 'aarch64', 'officefish-build',
    'https://github.com/newuser124531/officefish'
]);

const personal = [
    /\b(?:10\.\d{1,3}\.\d{1,3}\.\d{1,3}|192\.168\.\d{1,3}\.\d{1,3}|172\.(?:1[6-9]|2\d|3[01])\.\d{1,3}\.\d{1,3})\b/,
    /(?:\/Users\/|\/home\/)(?!defaultuser(?:\/|\b))[A-Za-z][\w.-]*\//,
    /[\w.+-]+@(?:proton\.me|protonmail\.com|pm\.me)\b/i
];

function checkPaths(list, prefix) {
    for (const entry of list) {
        assert.ok(entry.startsWith(prefix), 'Unexpected package path');
        assert.ok(!/(?:^|\/)\.\.(?:\/|$)|(?:^|\/)(?:\.git|\.DS_Store|ASC\.ttf)(?:\/|$)/.test(entry),
                  'Archive contains an excluded path');
        assert.ok(!personal.some(test => test.test(entry)), 'Archive pathname contains private metadata');
    }
}

const prefix = `OfficeFish-${version}/`;
checkPaths(source, prefix);
checkPaths(payload, '/usr/');
let files = 0;
for (const entry of source) {
    if (entry.endsWith('/'))
        continue;
    const relative = entry.slice(prefix.length);
    const data = fs.readFileSync(path.join(root, relative));
    ++files;
    // Third-party source is pinned and carries its own author and test data.
    if (!relative.startsWith('third_party/') && !data.includes(0)) {
        const text = data.toString('utf8');
        assert.ok(!personal.some(test => test.test(text)), `Private metadata in ${relative}`);
    }
}
assert.ok(payload.includes('/usr/bin/harbour-officefish'), 'The native executable is missing');
assert.ok(payload.includes('/usr/share/applications/harbour-officefish.desktop'), 'The launcher is missing');
assert.ok(payload.includes('/usr/share/licenses/harbour-officefish/UPSTREAM.md'), 'Source notices are missing');
assert.ok(!payload.some(item => /\.(apk|dex)$/i.test(item)), 'Unexpected Android component');
console.log(`Verified ${files} source files, RPM metadata and ${payload.length} payload paths.`);
