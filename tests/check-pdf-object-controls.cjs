'use strict';

const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');

const source = readFileSync(process.argv[2], 'utf8').split('\n')
    .filter(line => /^\+[^+]/.test(line)).map(line => line.slice(1)).join('\n');
const start = source.indexOf('function displayedRectangle');
const end = source.indexOf('\n\t};', source.indexOf('engine["rotatePdfObject"]')) + 4;
assert.ok(start >= 0 && end > start);

const engine = {};
let rect = [10, 20, 40, 45];
let rotation = 0;
let locked = false;
let editable = true;
let fieldHits = 0;
const field = {
    GetPage: () => 0, GetRect: () => rect, SetRect: value => { rect = Array.from(value); },
    IsReadOnly: () => false, IsHidden: () => false, GetRotate: () => rotation,
    SetRotate: value => { rotation = value; }
};
const state = {dirtyPages:{}};
const identity = {TransformPointX: (x) => x, TransformPointY: (x, y) => y};
const transform = {TransformPointX: (x, y) => y, TransformPointY: (x) => 100 - x};
let matrix = identity;
const viewer = {
    file:{removeSelection: () => {}},
    getPageDrawingByMouse: () => null, getPageAnnotByMouse: () => null,
    getPageFieldByMouse: () => { ++fieldHits; return field; }
};
const actions = [];
const doc = {
    pagesTransform:[{normal:identity}],
    SetMouseDownObject: () => {}, GetPageInfo: () => ({IsDeleteLock:() => locked}),
    DoAction: (change, description) => { actions.push(description); return change(); }
};
const context = {
    engine, viewer, doc, state, layoutField:null, AscDFH:{historydescription_Pdf_ChangeField:1},
    AscCommon:{global_mouseEvent:{X:3,Y:4}}, api:{canEdit:() => editable}, finishComposing:() => {},
    toViewer:(page, x, y) => [x, y], pageSize:() => [100, 120],
    fromPage:(page, x, y) => matrix === identity ? [x, y] : [100 - y, x],
    selectedDrawings:() => []
};
runInNewContext(source.slice(start, end), context);
engine.pdfSelectObject(0, 25, 30);
assert.equal(fieldHits, 1);
assert.deepEqual(context.AscCommon.global_mouseEvent, {X:3,Y:4});

engine.pdfTransformObject(0, 25, 30, 35, 35, 'move', false);
assert.deepEqual(rect, [20, 25, 50, 50]);
engine.pdfTransformObject(0, 50, 50, 65, 60, 'resize', false);
assert.deepEqual(rect, [20, 25, 65, 60]);
assert.ok(state.dirtyPages[0]);

matrix = transform;
doc.pagesTransform[0].normal = transform;
rect = [10, 20, 40, 45];
engine.pdfTransformObject(0, 65, 25, 70, 33, 'move', false);
assert.deepEqual(rect, [18, 15, 48, 40]);
engine.rotatePdfField(90);
assert.equal(rotation, 90);

locked = true;
assert.throws(() => engine.rotatePdfField(90), /locked/);
locked = false;
editable = false;
assert.throws(() => engine.pdfTransformObject(0, 70, 33, 80, 40, 'move', false), /locked/);
assert.equal(actions.length, 4);
engine.clearPdfObject();
assert.throws(() => engine.rotatePdfField(90), /Select a PDF form field/);
console.log('PDF selection, field move and resize, rotated coordinates, and lock checks passed.');
