'use strict';

const assert = require('node:assert/strict');
const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');

const source = readFileSync(process.argv[2], 'utf8');
const engine = {};
function command(name) {
    const start = source.indexOf('engine["' + name + '"] = function');
    const end = source.indexOf('\n\t};', start);
    assert.ok(start >= 0 && end > start, name);
    return source.slice(start, end + 4);
}
const pages = [{id:0}, {id:1}, {id:2}, {id:3}];
const state = {dirtyPages:{}};
const viewRect = () => ({x:0, y:0, r:1, b:1});
const viewer = {currentPage:0, getViewingRect:viewRect};
let addCalls = 0;
let targetStarted = false;
let targetMoved = false;
const doc = {
    GetPageInfo: index => pages[index],
    DoAction: callback => callback(),
    AddFreeTextAnnot(type, page) {
        assert.equal(type, 1);
        assert.equal(page, 2);
        const point = viewer.getViewingRect();
        assert.ok(point.x >= 0 && point.x <= 1 && point.y >= 0 && point.y <= 1);
        assert.equal(point.x, point.r);
        assert.equal(point.y, point.b);
        this.mouseDownAnnot = {
            IsFreeText: () => true,
            GetPage: () => page,
            Recalculate: () => {},
            GetDocContent: () => ({MoveCursorToStartPos: () => { targetMoved = true; }, RecalculateCurPos: () => {}})
        };
        addCalls++;
    },
    SetNeedUpdateTarget: () => {},
    MovePages: ([index], target) => pages.splice(target, 0, pages.splice(index, 1)[0])
};
engine.clearPdfObject = () => { doc.mouseDownAnnot = null; };
const context = {
    engine, doc, viewer, state,
    api:{canEdit: () => true, asc_CanRemovePages: () => true},
    drawingDocument:{TargetStart: () => { targetStarted = true; }},
    pageSize: () => [220, 300], PT_TO_MM:25.4/72,
    AscPDF:{FREE_TEXT_INTENT_TYPE:{freeText:1}},
    AscDFH:{historydescription_Pdf_MovePage:2, historydescription_Pdf_AddAnnot:3},
    layout:() => {}, allPagesChanged:() => {}
};
runInNewContext(command('addFreeText') + '\n' + command('moveOfficeFishPdfPage'), context);
engine.addFreeText(2, 1, 295);
assert.equal(addCalls, 1);
assert.equal(viewer.currentPage, 2);
assert.equal(viewer.getViewingRect, viewRect);
assert.equal(targetStarted, true);
assert.equal(targetMoved, true);
assert.equal(state.dirtyPages[2], true);
doc.DoAction = () => false;
assert.throws(() => engine.addFreeText(2, 40, 40), /could not insert/);
assert.equal(viewer.getViewingRect, viewRect);
doc.DoAction = callback => callback();

engine.moveOfficeFishPdfPage(0, 3);
assert.deepEqual(pages.map(page => page.id), [1, 2, 3, 0]);
engine.moveOfficeFishPdfPage(3, 1);
assert.deepEqual(pages.map(page => page.id), [1, 0, 2, 3]);
assert.throws(() => engine.moveOfficeFishPdfPage(0, 0), /could not move/);
doc.MovePages = () => {};
assert.throws(() => engine.moveOfficeFishPdfPage(0, 2), /could not move/);
console.log('PDF text-box creation, cursor activation, and page reorder checks passed.');
