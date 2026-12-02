'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {createGame,Arcade}=require('./harness');
const catalog=require('../../Resources/Arcade/mystery-catalog.json');
const rules=Arcade.rules.mystery;
const plain=value=>JSON.parse(JSON.stringify(value));
const click=(g,action)=>g.click('[data-action="'+action+'"]');
function visit(g,id){click(g,'tab-story');click(g,'scene-'+id);click(g,'investigate');}
function advance(g){click(g,'tab-story');click(g,'advance');}
function link(g,a,b,claim){click(g,'tab-evidence');click(g,'clear');click(g,'clue-'+a);click(g,'clue-'+b);click(g,'link-'+claim);}
function decide(g,id){click(g,'tab-story');click(g,'decide-'+id);}
function corePath(g){
  visit(g,'pier');visit(g,'clocktower');visit(g,'entrance');link(g,'ferry','watch','timeline');
  advance(g);visit(g,'archive');visit(g,'customs');visit(g,'waterlab');visit(g,'canalgate');
  link(g,'keybook','brass','access');link(g,'manifest','lab','motive');advance(g);
}
function rescuePath(g){advance(g);visit(g,'canalgate');advance(g);visit(g,'northbank');link(g,'canal','tapping','location');}

test('mystery metadata registers a complete three-chapter original case',()=>{
  assert.equal(catalog.length,1);assert.equal(catalog[0].id,'nightarchive');assert.equal(catalog[0].category,'悬疑与生存');
  assert.equal(rules.chapters.length,3);assert.equal(rules.scenes.length,15);assert.equal(Object.keys(rules.clues).length,12);assert.equal(Object.keys(rules.deductions).length,5);
  assert.equal(new Set(rules.scenes.map(s=>s.id)).size,15);assert.ok(catalog[0].instructions.includes('自动存档'));
  const g=createGame('nightarchive');assert.equal(g.phase,'playing');assert.equal(g.snapshot().actions,4);assert.ok(g.root.textContent.includes('人物档案'));g.dispose();
});
test('each scene is reachable with real distinct investigation text and results',()=>{
  const results=new Set();
  for(const scene of rules.scenes){
    const g=createGame('nightarchive');for(let i=0;i<scene.chapter;i++)advance(g);const before=g.snapshot().actions;visit(g,scene.id);
    const s=g.snapshot();assert.ok(s.visited.includes(scene.id));assert.equal(s.actions,before-1);assert.ok(scene.body.length>50);results.add(s.message);
    if(scene.clue)assert.ok(s.clues.includes(scene.clue));if(scene.flag)assert.equal(s[scene.flag],true);g.dispose();
  }
  assert.equal(results.size,15);
});
test('clicking through investigation, four proven deductions, gear and backup rescues Lin and exposes Zhou',()=>{
  const g=createGame('nightarchive');corePath(g);visit(g,'northbank');visit(g,'boathouse');visit(g,'telegraph');visit(g,'shelter');link(g,'tapping','canal','location');
  assert.equal(g.snapshot().actions,1);assert.equal(g.snapshot().deductions.length,4);assert.equal(g.phase,'playing');
  decide(g,'rescue');const s=g.snapshot();assert.equal(s.ending,'truth');assert.equal(g.phase,'finished');assert.ok(g.score>=1000);assert.ok(s.logs.at(-1).includes('最后决定'));
  assert.ok(g.root.querySelector('.mystery-ending').textContent.includes('林岚补全了证言'));assert.ok(g.root.querySelector('.mystery-ending').textContent.includes('唐禾留在亮灯的避潮站'));
  assert.deepEqual(plain(g.api.load()),s);g.dispose();
});
test('rescue ending depends on actual location proof and equipment, not merely selecting rescue',()=>{
  const lost=createGame('nightarchive');advance(lost);advance(lost);decide(lost,'rescue');assert.equal(lost.snapshot().ending,'lost-route');
  const tide=createGame('nightarchive');rescuePath(tide);decide(tide,'rescue');assert.equal(tide.snapshot().ending,'tide');
  const saved=createGame('nightarchive');rescuePath(saved);visit(saved,'boathouse');decide(saved,'rescue');assert.equal(saved.snapshot().ending,'rescue');
  assert.ok(rules.endingFor(saved.snapshot(),'rescue').text.includes('案件将在日后继续'));
});
test('public exposure needs all three proofs and a preserved copy',()=>{
  const exposed=createGame('nightarchive');corePath(exposed);visit(exposed,'telegraph');decide(exposed,'expose');assert.equal(exposed.snapshot().ending,'exposed');
  const noCopy=createGame('nightarchive');corePath(noCopy);decide(noCopy,'expose');assert.equal(noCopy.snapshot().ending,'unproven');
  const noProof=createGame('nightarchive');advance(noProof);advance(noProof);visit(noProof,'telegraph');decide(noProof,'expose');assert.equal(noProof.snapshot().ending,'unproven');
});
test('wrong suspect and voluntary retreat have separate explained endings',()=>{
  const wrong=createGame('nightarchive');advance(wrong);advance(wrong);decide(wrong,'accuse-doctor');assert.equal(wrong.snapshot().ending,'wrongful');assert.ok(rules.endingFor(wrong.snapshot(),'accuse-doctor').text.includes('问询撤销'));
  const retreat=createGame('nightarchive');advance(retreat);advance(retreat);visit(retreat,'telegraph');decide(retreat,'withdraw');assert.equal(retreat.snapshot().ending,'retreat');assert.ok(rules.endingFor(retreat.snapshot(),'withdraw').text.includes('副本交给检查站'));
});
test('two independent medical records establish the doctors alibi without advancing time',()=>{
  const g=createGame('nightarchive');visit(g,'clinic');visit(g,'teahouse');const actions=g.snapshot().actions;link(g,'medicine','clinic','doctor');assert.equal(g.snapshot().deductions[0],'doctor');assert.equal(g.snapshot().actions,actions);
  assert.ok(g.root.textContent.includes('独立收据共同覆盖 21:20'));assert.equal(g.snapshot().chapter,0);
});
test('mismatched evidence consumes one finite action and repeated identical guesses cannot spend it twice',()=>{
  const g=createGame('nightarchive');visit(g,'pier');visit(g,'clocktower');link(g,'ferry','watch','access');
  assert.equal(g.snapshot().actions,1);assert.equal(g.snapshot().deductions.length,0);assert.equal(g.snapshot().mistakes.length,1);assert.ok(g.snapshot().logs.at(-1).includes('未成立'));
  click(g,'link-access');assert.equal(g.snapshot().actions,1);assert.equal(g.snapshot().mistakes.length,1);
  click(g,'link-timeline');assert.equal(g.snapshot().actions,1);assert.ok(g.snapshot().deductions.includes('timeline'));assert.deepEqual(g.snapshot().selected,[]);
});
test('one clue cannot prove a conclusion and selection is bounded to two acquired clues',()=>{
  const g=createGame('nightarchive');visit(g,'pier');visit(g,'clocktower');visit(g,'entrance');click(g,'tab-evidence');click(g,'clue-ferry');click(g,'link-timeline');assert.equal(g.snapshot().deductions.length,0);
  click(g,'clue-watch');click(g,'clue-keybook');assert.deepEqual(g.snapshot().selected,['ferry','watch']);click(g,'clue-brass');assert.deepEqual(g.snapshot().selected,['ferry','watch']);click(g,'clue-ferry');assert.deepEqual(g.snapshot().selected,['watch']);
});
test('repeat visits do not farm actions or evidence; unreleased chapters are guarded',()=>{
  const g=createGame('nightarchive');click(g,'scene-northbank');assert.equal(g.snapshot().scene,'pier');click(g,'decide-rescue');assert.equal(g.phase,'playing');
  visit(g,'pier');const s=g.snapshot();click(g,'investigate');assert.deepEqual(g.snapshot(),s);assert.equal(s.actions,3);assert.deepEqual(s.clues,['ferry']);
});
test('unspent actions carry over and earlier locations remain usable',()=>{
  const g=createGame('nightarchive');advance(g);assert.equal(g.snapshot().actions,8);advance(g);assert.equal(g.snapshot().actions,12);
  visit(g,'pier');assert.ok(g.snapshot().clues.includes('ferry'));assert.equal(g.snapshot().chapter,2);assert.equal(g.snapshot().actions,11);click(g,'advance');assert.equal(g.snapshot().actions,11);
});
test('zero actions still permits correct deductions and a final decision',()=>{
  const g=createGame('nightarchive');advance(g);advance(g);
  for(const id of ['pier','clocktower','entrance','clinic','teahouse','archive','customs','waterlab','canalgate','telephone','northbank','lighthouse'])visit(g,id);
  assert.equal(g.snapshot().actions,0);visit(g,'boathouse');assert.equal(g.snapshot().gear,false);
  link(g,'ferry','watch','access');assert.equal(g.snapshot().mistakes.length,0);link(g,'ferry','watch','timeline');assert.ok(g.snapshot().deductions.includes('timeline'));assert.equal(g.snapshot().actions,0);
  decide(g,'withdraw');assert.equal(g.phase,'finished');assert.equal(g.snapshot().ending,'retreat');
});
test('pause freezes the complete narrative state, guards every button, and resume restores input',()=>{
  const g=createGame('nightarchive');visit(g,'pier');g.pause();const before=g.snapshot();g.tick(300);for(const b of g.root.querySelectorAll('button'))g.click(b);assert.deepEqual(g.snapshot(),before);
  g.resume();visit(g,'clocktower');assert.equal(g.snapshot().clues.length,2);g.dispose();assert.equal(g.root.children.length,0);assert.equal(g.phase,'disposed');
});
test('active save recreates every selected clue, proven link, log, action and page',()=>{
  let lastSave;const g=createGame('nightarchive',{onSave:value=>{lastSave=value;}});visit(g,'pier');visit(g,'clocktower');link(g,'watch','ferry','timeline');advance(g);visit(g,'customs');click(g,'tab-evidence');click(g,'clue-manifest');
  const s=g.snapshot();assert.deepEqual(plain(lastSave),s);const restored=createGame('nightarchive',{savedState:lastSave});assert.deepEqual(restored.snapshot(),s);assert.equal(restored.phase,'playing');assert.equal(restored.root.querySelector('[data-action="clue-manifest"]').getAttribute('aria-pressed'),'true');
  visit(restored,'waterlab');link(restored,'manifest','lab','motive');assert.ok(restored.snapshot().deductions.includes('motive'));
});
test('finished save restores the same ending and remains immutable under input',()=>{
  const g=createGame('nightarchive');rescuePath(g);visit(g,'boathouse');decide(g,'rescue');const before=g.snapshot();const restored=createGame('nightarchive',{savedState:g.api.load()});
  assert.deepEqual(restored.snapshot(),before);assert.equal(restored.phase,'finished');for(const b of restored.root.querySelectorAll('button'))restored.click(b);restored.tick(100);assert.deepEqual(restored.snapshot(),before);
});
test('damaged, future, fabricated and inconsistent saves safely restart',()=>{
  const base=createGame('nightarchive').snapshot();const bad=[null,{},[],{...base,version:900},{...base,actions:-1},{...base,clues:['ferry']},{...base,deductions:['motive']},{...base,gear:true},{...base,scene:'northbank'},{...base,chapter:2},{...base,ending:'truth',decision:'rescue'},{...base,logs:[1]},{...base,mistakes:['access:ferry:watch']},{...base,selected:['lab']},{...base,view:'unknown'}];
  for(const savedState of bad){const g=createGame('nightarchive',{savedState});assert.deepEqual(g.snapshot(),base);assert.equal(g.phase,'playing');g.dispose();}
});
test('all rule transitions used during a real play remain valid exact restorations',()=>{
  const g=createGame('nightarchive');const actions=[()=>visit(g,'pier'),()=>visit(g,'clocktower'),()=>link(g,'ferry','watch','access'),()=>link(g,'ferry','watch','timeline'),()=>advance(g),()=>visit(g,'canalgate'),()=>advance(g),()=>visit(g,'northbank'),()=>link(g,'tapping','canal','location'),()=>visit(g,'boathouse'),()=>decide(g,'rescue')];
  for(const action of actions){action();const s=g.snapshot();assert.deepEqual(plain(rules.restore(s)),s);assert.ok(Buffer.byteLength(JSON.stringify(s))<65536);}
});
