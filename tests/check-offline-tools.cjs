'use strict';

const { readFileSync } = require('node:fs');
const { runInNewContext } = require('node:vm');
const assert = require('node:assert/strict');

const patch = readFileSync(process.argv[2], 'utf8');
const code = patch.split('\n').filter(line => /^\+[^+]/.test(line)).map(line => line.slice(1)).join('\n');
const engine = {};
class Transition {
    put_TransitionType(value) { this.type = value; }
    put_TransitionOption(value) { this.option = value; }
    put_TransitionDuration(value) { this.duration = value; }
    put_SlideAdvanceOnMouseClick(value) { this.onClick = value; }
    put_SlideAdvanceAfter(value) { this.timed = value; }
    put_SlideAdvanceDuration(value) { this.delay = value; }
}
const applied = [];
const selected = {c1:0, c2:1, r1:0, r2:4, clone() { return {...this}; }};
const props = {_newSelection:{...selected}};
const requests = [];
runInNewContext(code, {
    engine,
    api: {
        ApplySlideTransition: value => applied.push(value),
        SlideTransitionApplyToAll: () => applied.push('all'),
        asc_getSortProps: () => props,
        asc_setSortProps: (options, cancelled) => requests.push([options, cancelled])
    },
    Asc: {
        CAscSlideTransition: Transition,
        c_oAscSlideTransitionTypes: {None:0, Fade:1, Push:2, Wipe:3},
        c_oAscSlideTransitionParams: {Fade_Smoothly:0},
        CSortPropertiesLevel: class {},
        c_oAscSortOptions: {ByValue:6}
    },
    allPagesChanged: () => {},
    edit: action => action,
    view: () => ({
        isSelectOnShape:false, setSelection:range => requests.push(range),
        model:{selectionRange:{ranges:[selected], getLast:() => selected}}
    }),
    lastWarning: null
});
engine.setOfficeFishTransition({effect:'push', direction:2, duration:500,
    onClick:true, timed:true, delay:1750, all:true});
assert.equal(applied[0].duration, 500);
assert.equal(applied[0].delay, 1750);
assert.equal(applied[1], 'all');
assert.throws(() => engine.setOfficeFishTransition({effect:'push', direction:0,
    duration:500, onClick:true, timed:false, delay:0}), /direction/);
assert.throws(() => engine.officeFishSort([{column:2, descending:false}], true), /sort columns/);
engine.officeFishSort([{column:1, descending:true}], true);
assert.equal(props._newSelection.r1, 1);
assert.equal(props.levels[0].index, 1);
assert.equal(props.levels[0].descending, true);
assert.equal(requests.at(-1)[1], false);
console.log('Slide transition parameters and worksheet range guards passed.');
