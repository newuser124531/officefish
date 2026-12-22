'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const qml = fs.readFileSync(process.argv[2], 'utf8');
const jump = qml.match(/    function goToPage\(index\) \{[\s\S]*?\n    \}/);
assert.ok(jump);
const snapshots = [];
let y = 0;
const context = {
    continuous: true,
    sheet: false,
    layout: { pages: [{ y: 0 }, { y: 500 }, { y: 1000 }, { y: 1500 }] },
    requestedPage: 0,
    positioning: false,
    positionChanged: { restart() {} },
    schedule() {},
    readingChanged() { snapshots.push(context.requestedPage); },
    viewArea: {
        contentHeight: 1800,
        height: 800,
        cancelFlick() {},
        get contentY() { return y; },
        set contentY(value) {
            if (value !== y) {
                y = value;
                context.readingChanged();
            }
        }
    }
};
vm.createContext(context);
vm.runInContext(jump[0], context);
context.goToPage(2);
assert.equal(snapshots.at(-1), 2);
context.goToPage(3);
assert.equal(y, 1000, 'last jump should share the same clamped scroll position');
assert.equal(snapshots.at(-1), 3, 'persist the latest page even when the offset stays the same');
assert.equal(context.positioning, false);
console.log('Continuous PDF page jumps publish their settled page and scroll position.');
