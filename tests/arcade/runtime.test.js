'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const {createGame, Arcade} = require('./harness');
Arcade.register('runtime-fixture', api => {
  let updates = 0, clicks = 0, fired = 0, keyEvents = 0;
  api.root.append(api.button('test', () => { clicks++; api.score(clicks * 10); }));
  api.loop(() => updates++); api.every(1, () => fired++); api.onKey(() => keyEvents++);
  return {getState: () => ({updates, clicks, fired, keyEvents})};
});
test('pause freezes timers, buttons, physics and key input; resume restarts them', () => {
  const g = createGame('runtime-fixture', {seed: 9});
  g.tick(1.1); g.click('button'); g.key('ArrowRight', true);
  assert.equal(g.keys, undefined); assert.equal(g.api.keys.size, 1); assert.equal(g.score, 10);
  g.pause(); const before = JSON.stringify(g.snapshot()); assert.equal(g.api.keys.size, 0);
  g.tick(50); g.click('button'); g.key('ArrowLeft', true);
  assert.equal(JSON.stringify(g.snapshot()), before); assert.equal(g.phase, 'paused');
  g.resume(); g.tick(1.1); g.click('button'); assert.equal(g.score, 20); assert.equal(g.snapshot().fired, 2); g.dispose();
});
test('finished sessions reject all game inputs and disposal removes listeners', () => {
  const g = createGame('runtime-fixture'); const button = g.root.querySelector('button');
  g.api.end('done', 42); const before = JSON.stringify(g.snapshot());
  g.resume(); g.tick(2); button.click(); g.key('x', true); assert.equal(JSON.stringify(g.snapshot()), before);
  g.dispose(); button.click(); assert.equal(g.phase, 'disposed'); assert.equal(g.root.children.length, 0); assert.equal(button.listeners.get('click').size, 0);
});
test('seeded random is deterministic and shuffle does not mutate original', () => {
  const a = createGame('runtime-fixture', {seed: 123}), b = createGame('runtime-fixture', {seed: 123});
  for (let i = 0; i < 100; i++) assert.equal(a.api.random(), b.api.random());
  const original = [1,2,3,4]; const shuffled = a.api.shuffle(original); assert.deepEqual(original, [1,2,3,4]); assert.deepEqual([...shuffled].sort(), original); a.dispose(); b.dispose();
});
test('saves are deep copies and survive session disposal without cross-game state', () => {
  let persisted;
  const original={version:1,chapter:2,clues:['钟楼']};
  const g=createGame('runtime-fixture',{savedState:original,onSave:value=>{persisted=value}});
  original.chapter=99;
  assert.equal(g.api.load().chapter,2);
  const loaded=g.api.load();loaded.clues.push('fake');assert.equal(g.api.load().clues.length,1);
  g.api.save({version:1,chapter:3,clues:['钥匙']});persisted.chapter=80;
  assert.equal(g.api.load().chapter,3);
  const state=g.api.load();g.dispose();g.api.save({chapter:100});assert.equal(persisted.chapter,80);
  const resumed=createGame('runtime-fixture',{savedState:state});assert.equal(resumed.api.load().chapter,3);
  resumed.api.clearSave();assert.equal(resumed.api.load(),null);resumed.dispose();
  const fresh=createGame('runtime-fixture');assert.equal(fresh.api.load(),null);fresh.dispose();
});
test('corrupt and oversized saves are rejected and never replace valid progress', () => {
  const g=createGame('runtime-fixture',{savedState:{version:1,chapter:2}});
  const cycle={};cycle.self=cycle;
  for(const invalid of [[],3,'text',{n:NaN},{n:Infinity},{n:undefined},cycle,{text:'中'.repeat(30000)}]) {
    assert.throws(()=>g.api.save(invalid));assert.equal(g.api.load().chapter,2);
  }
  g.dispose();
  const fresh=createGame('runtime-fixture',{savedState:cycle});assert.equal(fresh.api.load(),null);fresh.dispose();
});
