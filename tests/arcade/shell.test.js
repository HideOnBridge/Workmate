'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {Arcade,createShell}=require('./harness');
Arcade.register('shell-fixture',api=>{
  let moves=0;
  api.onKey((key,down)=>{if(down)moves++});
  api.root.append(api.button('加分',()=>{moves++;api.score(moves*10)}));
  return {getState:()=>({moves})};
});
Arcade.register('shell-story-fixture',api=>{
  let moves=api.load()?.moves??0;
  api.root.append(api.button('推进故事',()=>{moves++;api.score(moves*10);api.save({version:1,moves})}));
  api.root.append(api.button('结束故事',()=>{api.save({version:1,moves,ended:true});api.end('证据已公开，幸存者获救',moves*10)}));
  return {getState:()=>({moves})};
});
test('three-minute break is real active time, freezes inputs, extends one minute and resets on restart',()=>{
  const t=createShell(), s=t.shell, el=id=>t.document.getElementById(id);
  s.start('shell-fixture',{best:20,instructions:'操作说明'});
  t.frame(179);assert.equal(s.snapshot().breakDue,false);t.frame(1);
  assert.equal(s.snapshot().phase,'paused');assert.equal(s.snapshot().breakDue,true);assert.equal(el('overlay').hidden,false);
  const before=JSON.stringify(s.snapshot());t.frame(500);assert.equal(JSON.stringify(s.snapshot()),before);
  el('continue').click();assert.equal(s.snapshot().phase,'playing');assert.equal(s.snapshot().breakDue,false);
  t.frame(59);assert.equal(s.snapshot().phase,'playing');t.frame(1);assert.equal(s.snapshot().phase,'paused');
  s.restart();assert.equal(s.snapshot().elapsed,0);assert.equal(s.snapshot().best,20);s.dispose();
});
test('blur pauses; letter p pauses outside inputs and remains available inside text fields',()=>{
  const t=createShell(),s=t.shell; s.start('shell-fixture');
  const input=t.document.createElement('input');
  t.dispatch({type:'keydown',key:'p',target:input});assert.equal(s.snapshot().phase,'playing');assert.equal(s.snapshot().state.moves,1);
  t.dispatch({type:'keydown',key:'p',target:t.document.body});assert.equal(s.snapshot().phase,'paused');
  t.dispatch({type:'keydown',key:'p',target:t.document.body});assert.equal(s.snapshot().phase,'playing');
  t.dispatch({type:'blur'});assert.equal(s.snapshot().phase,'paused');s.dispose();
});
test('scores report per game only on a new record; close message includes matching id',()=>{
  const t=createShell(),s=t.shell;s.start('shell-fixture',{best:10});
  const game=t.document.getElementById('game');game.querySelector('button').click();game.querySelector('button').click();
  assert.equal(s.snapshot().best,20);assert.equal(t.messages.filter(m=>m.type==='score').length,1);
  t.document.getElementById('leave').click();
  assert.ok(t.messages.some(m=>m.type==='close'&&m.id==='shell-fixture'));s.dispose();
});
test('focused buttons keep native Space and Enter activation without duplicate game keys',()=>{
  const t=createShell(),s=t.shell;s.start('shell-fixture');
  const button=t.document.getElementById('game').querySelector('button');let prevented=0;
  for(const key of [' ','Enter'])t.dispatch({type:'keydown',key,target:button,preventDefault(){prevented++}});
  assert.equal(prevented,0);assert.equal(s.snapshot().state.moves,0);
  button.click();assert.equal(s.snapshot().state.moves,1);s.dispose();
});
test('story saves bridge immediately; cancel restart preserves state; confirmation creates a fresh run',()=>{
  const t=createShell(),s=t.shell,el=id=>t.document.getElementById(id);
  s.start('shell-story-fixture',{persistent:true,savedState:{version:1,moves:3},best:80});
  assert.equal(s.snapshot().state.moves,3);
  el('game').querySelector('button').click();
  assert.equal(t.messages.find(m=>m.type==='save').value.moves,4);
  s.restart();assert.equal(s.snapshot().phase,'paused');assert.equal(el('cancel-restart').hidden,false);
  assert.equal(s.snapshot().state.moves,4);s.resume();assert.equal(s.snapshot().phase,'paused');
  el('cancel-restart').click();el('continue').click();assert.equal(s.snapshot().phase,'playing');assert.equal(s.snapshot().state.moves,4);
  s.restart();el('continue').click();assert.equal(s.snapshot().phase,'playing');assert.equal(s.snapshot().state.moves,0);assert.equal(s.snapshot().best,80);
  assert.equal(t.messages.filter(m=>m.type==='save').at(-1).value,null);
  s.dispose();
});
test('a closed story restores bridged progress and Escape cancels a pending restart',()=>{
  const t=createShell(),s=t.shell,el=id=>t.document.getElementById(id);
  s.start('shell-story-fixture',{persistent:true});el('game').querySelector('button').click();
  const saved=t.messages.find(m=>m.type==='save').value;s.dispose();
  s.start('shell-story-fixture',{persistent:true,savedState:saved});assert.equal(s.snapshot().state.moves,1);
  s.restart();t.dispatch({type:'keydown',key:'Escape',target:el('continue')});
  assert.equal(el('cancel-restart').hidden,true);el('continue').click();assert.equal(s.snapshot().state.moves,1);s.dispose();
});
test('finished stories show readable results without resuming inputs or overwriting progress',()=>{
  const t=createShell(),s=t.shell,el=id=>t.document.getElementById(id);
  s.start('shell-story-fixture',{persistent:true});el('game').querySelectorAll('button')[1].click();
  assert.equal(s.snapshot().phase,'finished');assert.equal(el('view-result').hidden,false);
  assert.match(el('overlay-detail').textContent,/幸存者获救/);
  el('view-result').click();assert.equal(el('overlay').hidden,true);
  el('game').querySelector('button').click();assert.equal(s.snapshot().state.moves,0);
  s.restart();assert.equal(el('cancel-restart').hidden,false);
  el('cancel-restart').click();assert.equal(s.snapshot().phase,'finished');assert.equal(el('view-result').hidden,false);
  s.dispose();
});
test('save status waits for native confirmation and ignores stale acknowledgements',()=>{
  const t=createShell(),s=t.shell,el=id=>t.document.getElementById(id);
  s.start('shell-story-fixture',{persistent:true});el('game').querySelector('button').click();
  const first=t.messages.filter(m=>m.type==='save').at(-1);assert.equal(el('save-status').textContent,'正在保存…');
  el('game').querySelector('button').click();s.saved(first.revision,true);assert.equal(el('save-status').textContent,'正在保存…');
  const latest=t.messages.filter(m=>m.type==='save').at(-1);
  s.saved(latest.revision,false);assert.match(el('save-status').textContent,/未能保存/);
  s.saved(latest.revision,true);assert.equal(el('save-status').textContent,'进度已保存到本机');s.dispose();
});
