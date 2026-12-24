'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const { runInNewContext } = require('node:vm');
const [engineSource, pdfSource] = process.argv.slice(2).map(path => fs.readFileSync(path, 'utf8'));

function chunk(source, start, end) {
    const from = source.indexOf(start);
    const to = source.indexOf(end, from);
    assert.ok(from >= 0 && to > from, start);
    return source.slice(from, to);
}

const events = [];
const moving = { track: (...args) => events.push(['move', ...args]), trackEnd: word => events.push(['commit', word]) };
const resizing = {
    track: (x, y, event) => events.push(['resize', x, y, event.ShiftKey]),
    trackEnd: word => events.push(['commit', word])
};
const anchor = { Is_Inline: () => false };
const drawing = {
    createMoveTrack: () => moving, createResizeTrack: () => resizing,
    getCardDirectionByNum: handle => handle,
    getResizeCoefficients: (_handle, x, y) => ({ kd1: x / 20, kd2: y / 10 }),
    GetParaDrawing: () => anchor, canMove: () => true, canResize: () => true,
    GetPage: () => 0, changeFill: value => events.push(['fill', value])
};
const controller = {
    selectedObjects: [drawing],
    resetTrackState: () => { controller.track = null; },
    addTrackObject: track => { controller.track = track; },
    checkSelectedObjectsAndCallback: callback => callback(),
    checkSelectedObjectsProtection: () => false,
    changeCurrentState: next => { controller.current = next; },
    OnMouseMove: (_event, x, y, index) => events.push(['inline move', x, y, index]),
    OnMouseUp: (_event, x, y, index) => events.push(['inline commit', x, y, index])
};
function NativeState() {
    this.onMouseUp = (_event, x, y, page) => {
        assert.ok(controller.track);
        events.push(['native commit', x, y, page]);
    };
}
const engine = { finishComposingText: () => {} };
const item = { drawing, page:0 };
const context = {
    engine, isPresentation:false, mouseEvent: () => ({}),
    logicDocument:{ Document_Is_SelectionLocked: () => false },
    AscCommon:{ CMouseEventHandler:function () {}, changestype_Drawing_Props:1 },
    AscFormat:{ MoveState:NativeState, RotateState:NativeState, PreMoveInlineObject:NativeState },
    AscDFH:{}, editor:{ selectedDrawings: () => [item], drawingController: () => controller },
    drawingController: () => controller, view: () => ({isSelectOnShape:true}), edit: callback => callback,
    pageChanged: index => events.push(['page', index])
};
runInNewContext([
    chunk(engineSource, 'function officeFishTrackDrawing', 'function rgbColor'),
    chunk(engineSource, 'engine["transformOfficeFishWordObject"]', '// Selects from the start to the end point'),
    chunk(engineSource, 'engine["transformOfficeFishSheetObject"]', '// Frames of all drawings on the sheet')
].join('\n'), context);
engine.transformOfficeFishWordObject(0, 10, 10, 30, 40, 1, 'move', false);
assert.deepEqual(events.splice(0), [['move', 20, 30, 1], ['native commit', 30, 40, 1], ['page', 0], ['page', 1]]);
anchor.Is_Inline = () => true;
engine.transformOfficeFishWordObject(0, 10, 10, 30, 40, 1, 'move', false);
assert.deepEqual(events.splice(0), [['inline move', 30, 40, 1], ['inline commit', 30, 40, 1], ['page', 0], ['page', 1]]);
engine.transformOfficeFishWordObject(0, 20, 10, 30, 15, 0, 'resize', true);
assert.deepEqual(events.splice(0), [['resize', 1.5, 1.5, true], ['native commit', 30, 15, 0], ['page', 0], ['page', 0]]);
engine.transformOfficeFishSheetObject(10, 10, 24, 32, 'move', false);
assert.deepEqual(events.splice(0), [['move', 14, 22, 0], ['commit', false]]);
controller.checkSelectedObjectsProtection = () => true;
assert.throws(() => engine.transformOfficeFishSheetObject(1, 2, 3, 4, 'move', false), /protects/);
controller.checkSelectedObjectsProtection = () => false;
controller.checkSelectedObjectsAndCallback = () => {};
assert.throws(() => engine.transformOfficeFishSheetObject(1, 2, 3, 4, 'move', false), /could not change/);
assert.deepEqual(events, []);

let locked = false;
Object.assign(context, {
    doc: {GetPageInfo: () => ({IsDeleteLock: () => locked}), IsSelectionLocked: () => false,
        GetController: () => controller, DoAction: callback => callback()},
    api: {canEdit: () => false, restrictions:1},
    Asc: {c_oAscRestrictionType:{OnlyForms:1}}, nativePoint: (_page,x,y) => [x,y], PT_TO_MM:1,
    finishComposing: () => {}, state:{dirtyPages:{}}, viewer:{}, layoutField:null,
    selectedDrawings: () => [item], selectedShapes: () => [item], shapeFill: hex => ({fill:hex})
});
runInNewContext([
    chunk(pdfSource, 'function canEditPdfObjects', 'function changePdfRectangle'),
    chunk(pdfSource, 'engine["pdfTransformObject"]', 'engine["rotatePdfField"]'),
    chunk(pdfSource, 'engine["setShapeFill"]', 'engine["setShapeOutline"]')
].join('\n'), context);
engine.pdfTransformObject(0, 10, 10, 15, 25, 'move', false);
engine.setShapeFill('2288CC');
assert.deepEqual(events.splice(0), [['move', 5, 15, 0], ['native commit', 15, 25, 0], ['fill', '2288CC']]);
assert.equal(context.state.dirtyPages[0], true);
locked = true;
assert.throws(() => engine.pdfTransformObject(0, 10, 10, 15, 25, 'move', false), /locked/);
assert.throws(() => engine.setShapeFill('2288CC'), /locked/);
assert.deepEqual(events, []);
console.log('Word inline and floating moves, picture resize, sheet anchors, PDF geometry and fill checks passed.');
