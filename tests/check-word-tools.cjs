'use strict';

const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

let watermark;
let dimensions;
let bookmarked;
let selection = [];
function Fields() {}
for (const field of ['Api', 'Type', 'Text', 'IsDiagonal', 'Opacity', 'TextPr',
    'FontFamily', 'FontSize', 'Color', 'Width', 'Height'])
    Fields.prototype['put_' + field] = function (value) { this[field] = value; };
Fields.prototype.get_Type = function () { return this.Type || 'none'; };
Fields.prototype.get_Text = function () { return this.Text; };

const flow = {
    CurPage: 0,
    GetPageContentFrame() { return {X: 0, Y: 0, XLimit: 150, YLimit: 200}; },
    GoToBookmark(anchor) { bookmarked = anchor; },
    Document_UpdateSelectionState() {},
    GetCurrentParagraph() {
        return {Get_ParaContentPos() {}, Get_XYByContentPos() { return {PageNum: 2, X: 14, Y: 42}; }};
    }
};
const api = {
    WordControl: {m_oLogicDocument: flow},
    getSelectedElements() { return selection; },
    asc_GetWatermarkProps() { return watermark || new Fields(); },
    asc_SetWatermarkProps(value) { watermark = value; },
    asc_WatermarkRemove() { watermark = undefined; },
    get_OriginalSizeImage() { return {get_ImageWidth: () => 300, get_ImageHeight: () => 200}; },
    ImgApply(value) { dimensions = value; }
};
const editor = {};
vm.runInNewContext(fs.readFileSync(process.argv[2], 'utf8'), {
    eoEngine: editor, Asc: {editor: api, CAscWatermarkProperties: Fields, CTextProp: Fields, asc_CImgProperty: Fields,
        c_oAscWatermarkType: {None: 'none', Text: 'text'}, c_oAscTypeSelectElement: {Image: 'image', Hyperlink: 'link'}},
    AscCommon: {asc_CTextFontFamily: Fields, CreateAscColorCustom: () => '#a2a2a2'}
});
editor.setWordWatermark('Draft');
assert.deepEqual(JSON.parse(editor.wordWatermark()), {text: 'Draft', present: true});
editor.setWordWatermark('');
assert.deepEqual(JSON.parse(editor.wordWatermark()), {text: '', present: false});

selection = [{get_ObjectType: () => 'image', get_ObjectValue: () => ({get_ImageUrl: () => 'photo.png'})}];
editor.restorePictureSize();
assert.equal(dimensions.Width, 150);
assert.equal(dimensions.Height, 100);

selection = [{get_ObjectType: () => 'link', get_ObjectValue: () => ({
    get_Value: () => '', get_InternalHyperlink: () => ({GetAnchor: () => '_heading'})
})}];
assert.deepEqual(JSON.parse(editor.openWordLink()), {page: 2, x: 14, y: 42});
assert.equal(bookmarked, '_heading');
console.log('Word tools set and remove a watermark, fit the original image dimensions and follow a hidden heading bookmark.');
