'use strict';

const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');

const source = readFileSync(process.argv[2], 'utf8');
const start = source.indexOf('engine["selectOfficeFishObject"]');
const end = source.indexOf('// Selects from the start to the end point', start);
assert.ok(start > 0 && end > start);

let textTarget = true, locked = false, updated = 0, actions = 0, current = 0;
const transform = {
    offX:12, offY:15, extX:30, extY:20,
    setOffX(value) { this.offX = value; },
    setOffY(value) { this.offY = value; },
    setExtX(value) { this.extX = value; },
    setExtY(value) { this.extY = value; }
};
const shape = {spPr:{xfrm:transform}, transform:{}, canMove:() => true, canResize:() => true};
const controller = {
    resetSelection: () => { textTarget = false; },
    selectObject: (item, index) => { assert.equal(item, shape); assert.equal(index, current); }
};
const context = {
    isPresentation:true,
    engine:{
        gotoSlide: index => { current = index; context.logicDocument.CurPage = index; },
        mouse: () => {},
        finishComposingText: () => {}
    },
    editor:{drawingController:() => controller, selectedDrawings:() => textTarget ? [] : [{drawing:shape, page:current}]},
    logicDocument:{
        CurPage:0, Document_UpdateSelectionState:() => { updated++; },
        Document_Is_SelectionLocked:() => locked, StartAction:() => { actions++; },
        Recalculate:() => {}, FinalizeAction:() => {}
    },
    AscFormat:{getTargetTextObject:() => textTarget ? shape : null},
    AscCommon:{changestype_Drawing_Props:1, global_MatrixTransformer:{Invert:() => ({
        TransformPointX: x => x, TransformPointY: (_x,y) => y
    })}},
    AscDFH:{historydescription_CommonDrawings_EndTrack:1},
    pageChanged: index => { assert.equal(index, current); },
    selectWholeChart: () => {}
};
runInNewContext(source.slice(start, end), context);
context.engine.selectOfficeFishObject(1, 15, 30);
assert.equal(updated, 1);
assert.equal(current, 1);
context.engine.transformOfficeFishSlideObject(1, 12, 15, 26, 31, 'move', false);
assert.deepEqual([transform.offX, transform.offY], [26, 31]);
context.engine.transformOfficeFishSlideObject(1, 42, 35, 57, 45, 'resize', true);
assert.deepEqual([transform.extX, transform.extY], [45, 30]);
locked = true;
assert.throws(() => context.engine.transformOfficeFishSlideObject(1, 1, 1, 2, 2, 'move', false), /geometry/);
assert.throws(() => context.engine.transformOfficeFishSlideObject(0, 1, 1, 2, 2, 'move', false), /Select a shape/);
assert.equal(actions, 2);
console.log('Presentation text box selection, move, resize and lock checks passed.');
