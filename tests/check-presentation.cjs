'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

const navigation = {};
vm.runInNewContext(fs.readFileSync(process.argv[2], 'utf8'), navigation);
const slides = navigation.visibleSlides(5, [{hidden: true}, {}, {hidden: true}, {}, {hidden: true}]);

assert.deepEqual(Array.from(slides), [1, 3]);
assert.equal(navigation.startPosition(slides, 0), 0);
assert.equal(navigation.startPosition(slides, 2), 1);
assert.equal(navigation.startPosition(slides, 4), 1);
assert.equal(navigation.startPosition(navigation.visibleSlides(1, [{hidden: true}]), 0), -1);
assert.deepEqual(Array.from(navigation.visibleSlides(2, [])), [0, 1]);
console.log('Presentation navigation skips hidden slides and handles empty decks.');
