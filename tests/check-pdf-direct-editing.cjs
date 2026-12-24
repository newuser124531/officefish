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
let pageLocked = false;
const pages = [0, 1, 2, 3].map(id => ({id, IsDeleteLock: () => pageLocked}));
const restriction = {None:0, OnlyForms:1, View:2};
const state = {dirtyPages:{}};
const viewRect = () => ({x:0, y:0, r:1, b:1});
const viewer = {currentPage:0, getViewingRect:viewRect};
let addCalls = 0;
let targetStarted = false;
let targetMoved = false;
const doc = {
    GetPageInfo: index => pages[index],
    DoAction: callback => callback(),
    BlurActiveObject: () => {},
    GetController: () => ({resetSelection: () => {}}),
    RemoveAnnot: id => { removed = id; },
    RemoveDrawing: id => { removed = id; },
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
    api:{isViewMode: false, restrictions: restriction.OnlyForms,
        canEdit() { return this.restrictions === restriction.None && !this.isViewMode; },
        asc_CanRemovePages: () => true},
    Asc:{c_oAscRestrictionType:restriction},
    layoutField:null, layoutObject:null, finishComposing:() => {},
    selectedDrawings:() => [], pdfState:() => ({typing:false}),
    drawingDocument:{TargetStart: () => { targetStarted = true; }},
    pageSize: () => [220, 300], PT_TO_MM:25.4/72,
    AscPDF:{FREE_TEXT_INTENT_TYPE:{freeText:1}},
    AscDFH:{historydescription_Pdf_MovePage:2, historydescription_Pdf_AddAnnot:3, historydescription_Pdf_ContextMenuRemove:4},
    layout:() => {}, allPagesChanged:() => {}
};
const definitions = source.slice(source.indexOf('function canEditPdfObjects'), source.indexOf('function changePdfRectangle'))
    + source.slice(source.indexOf('function removablePdfObject'), source.indexOf('engine["deleteSelection"]'));
runInNewContext(definitions + [command('addFreeText'), command('moveOfficeFishPdfPage'), command('deleteSelection')].join('\n'), context);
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

context.api.restrictions = restriction.View;
assert.throws(() => engine.addFreeText(2, 40, 40), /locked/);
context.api.restrictions = restriction.OnlyForms;
pageLocked = true;
assert.throws(() => engine.addFreeText(2, 40, 40), /locked/);
pageLocked = false;

let removed;
context.layoutObject = {GetId: () => "ink", GetPage: () => 2, IsAnnot: () => true};
engine.deleteSelection();
assert.equal(removed, "ink");
context.layoutObject = {GetId: () => "line", GetPage: () => 2, IsDrawing: () => true};
pageLocked = true;
assert.throws(() => engine.deleteSelection(), /locked/);
assert.equal(removed, "ink");
pageLocked = false;
engine.deleteSelection();
assert.equal(removed, "line");

engine.moveOfficeFishPdfPage(0, 3);
assert.deepEqual(pages.map(page => page.id), [1, 2, 3, 0]);
engine.moveOfficeFishPdfPage(3, 1);
assert.deepEqual(pages.map(page => page.id), [1, 0, 2, 3]);
assert.throws(() => engine.moveOfficeFishPdfPage(0, 0), /could not move/);
doc.MovePages = () => {};
assert.throws(() => engine.moveOfficeFishPdfPage(0, 2), /could not move/);
console.log('PDF form-filling mode, text-box focus, object deletion, lock and page reorder checks passed.');
