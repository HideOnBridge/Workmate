'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {createGame,Arcade}=require('./harness');
const rules=Arcade.rules.stealth;
const json=value=>JSON.parse(JSON.stringify(value));
const keyFor={up:'ArrowUp',down:'ArrowDown',left:'ArrowLeft',right:'ArrowRight'};
function action(game,name){game.click(`[data-action="${name}"]`);return game.snapshot();}
function go(game,x,y){
  let attempts=0;
  while(game.snapshot().player.x!==x||game.snapshot().player.y!==y){
    assert.equal(game.phase,'playing','route must remain playable');
    let s=game.snapshot();
    const guard=s.guards[s.floor][0];
    if(guard.stun===0&&s.inventory.sedative>0&&Math.abs(guard.x-s.player.x)+Math.abs(guard.y-s.player.y)<=2&&rules.los(s,s.floor,s.player,guard))s=action(game,'sedative');
    const next=rules.path(s,s.floor,s.player,{x,y})[0];assert.ok(next,`reachable objective ${x},${y}`);
    const dir=next.x>s.player.x?'right':next.x<s.player.x?'left':next.y>s.player.y?'down':'up';
    game.key(keyFor[dir],true);game.key(keyFor[dir],false);
    assert.ok(++attempts<100,'objective reached without loops');
  }
}

test('three fixed floors have consistent walls, connected objectives and legal patrol routes',()=>{
  const s=rules.newState();s.badge=true;
  for(let f=0;f<3;f++){
    const floor=rules.floors[f];assert.equal(floor.rows.length,9);floor.rows.forEach(row=>assert.equal(row.length,13));
    for(let y=0;y<9;y++)for(let x=0;x<13;x++)if(floor.rows[y][x]!=='#')assert.ok(x===1&&y===1||rules.path(s,f,{x:1,y:1},{x,y}).length>0,`floor ${f}: ${x},${y} reachable`);
    floor.route.forEach(([x,y],i)=>{assert.notEqual(floor.rows[y][x],'#');const next=floor.route[(i+1)%floor.route.length];assert.equal(Math.abs(next[0]-x)+Math.abs(next[1]-y),1);});
  }
});

test('real keyboard movement, collision, sneak cost and waiting recovery',()=>{
  const game=createGame('signalzero',{seed:1});
  game.key('ArrowLeft',true);assert.equal(game.snapshot().turn,0);assert.equal(game.snapshot().player.x,1);
  action(game,'sneak');assert.equal(game.snapshot().turn,0);
  game.key('ArrowDown',true);assert.equal(game.snapshot().player.y,2);assert.equal(game.snapshot().stamina,5);assert.equal(game.snapshot().turn,1);
  action(game,'wait');assert.equal(game.snapshot().stamina,6);
  game.key('ArrowDown',true,{repeat:true});assert.equal(game.snapshot().turn,2,'held keys do not consume many tactical turns');game.dispose();
});

test('walls and closed doors block sight; facing and hiding govern detection',()=>{
  const s=rules.newState();
  assert.equal(rules.los(s,0,{x:3,y:3},{x:5,y:3}),false);
  assert.equal(rules.los(s,0,{x:3,y:2},{x:5,y:2}),false);s.badge=true;assert.equal(rules.los(s,0,{x:3,y:2},{x:5,y:2}),true);
  const g={x:8,y:2,dir:'right'};s.player={x:10,y:2,dir:'left'};assert.equal(rules.canSee(s,g),true);
  g.dir='left';assert.equal(rules.canSee(s,g),false);g.dir='right';s.hidden=true;assert.equal(rules.canSee(s,g),false);s.player.x=9;assert.equal(rules.canSee(s,g),true);
  assert.equal(rules.los(s,0,{x:3,y:1},{x:4,y:2}),false,'cannot see diagonally through a wall corner');
});

test('patrol prediction matches the next move and noise attracts investigation',()=>{
  let s=rules.newState();const expected=rules.nextGuard(s,s.guards[0][0]);s=rules.step(s,'wait');assert.equal(s.guards[0][0].x,expected.x);assert.equal(s.guards[0][0].y,expected.y);
  s.player={x:6,y:2,dir:'right'};s.badge=true;s.guards[0][0]={x:10,y:3,dir:'right',route:1,mode:'patrol',target:null,stun:0,search:0};
  const before=s.inventory.bait;s=rules.step(s,'bait');assert.equal(s.inventory.bait,before-1);assert.equal(s.guards[0][0].mode,'investigate');assert.equal(s.guards[0][0].target.x,10);assert.equal(s.guards[0][0].target.y,2);assert.equal(s.noise.remaining,2);
});

test('limited tools consume only on valid use and a hiding cabinet restores resolve',()=>{
  let s=rules.newState();let next=rules.step(s,'sedative');assert.equal(next.inventory.sedative,2);assert.equal(next.turn,0);
  s.player={x:8,y:2,dir:'right'};s.badge=true;s.guards[0][0]={x:9,y:2,dir:'left',route:0,mode:'chase',target:{x:8,y:2},stun:0,search:3};
  s=rules.step(s,'sedative');assert.equal(s.inventory.sedative,1);assert.equal(s.guards[0][0].stun,4);assert.equal(s.guards[0][0].x,9);
  for(let n=0;n<4;n++)s=rules.step(s,'wait');assert.equal(s.guards[0][0].stun,0);assert.equal(s.guards[0][0].x,9);
  s=rules.newState();s.player={x:3,y:3,dir:'up'};s.resolve=60;s=rules.step(s,'hide');assert.equal(s.hidden,true);s=rules.step(s,'wait');assert.equal(s.resolve,64);
  s=rules.step(s,'left');assert.equal(s.hidden,false);
});

test('multi-step locks, flashlight drain, reserve batteries and rescue decision have real costs',()=>{
  let s=rules.newState();s.player={x:11,y:1,dir:'right'};assert.equal(rules.step(s,'interact').floor,0);
  s.player={x:7,y:5,dir:'up'};assert.equal(rules.step(s,'interact').switches[0],false);s.badge=true;s=rules.step(s,'interact');assert.equal(s.switches[0],true);
  s.player={x:11,y:1,dir:'right'};assert.equal(rules.step(s,'interact').floor,0,'must read the authorization archive first');
  s=rules.newState();s=rules.step(s,'light');assert.equal(s.charge,17);const lit=rules.visibleCells(s).length;s=rules.step(s,'battery');assert.equal(s.charge,18);assert.equal(s.inventory.battery,1);s=rules.step(s,'light');assert.ok(rules.visibleCells(s).length<lit);
  s.floor=1;s.player={x:9,y:5,dir:'right'};s.inventory.battery=0;assert.equal(rules.step(s,'interact').switches[1],false);s.inventory.battery=1;s=rules.step(s,'interact');assert.equal(s.switches[1],true);assert.equal(s.inventory.battery,0);
  s.player={x:1,y:5,dir:'right'};s=rules.step(s,'interact');const turn=s.turn;assert.equal(s.pendingRescue,true);assert.equal(rules.step(s,'down').turn,turn);s=rules.step(s,'abandon');assert.equal(s.abandoned,true);assert.equal(s.rescued,false);assert.equal(s.inventory.medkit,1);
});

test('progress persists after every action, resumes identically and rejects damaged saves',()=>{
  let saved;const game=createGame('signalzero',{onSave:value=>{saved=json(value);}});action(game,'down');action(game,'sneak');action(game,'down');
  assert.equal(saved.turn,2);const snapshot=game.snapshot();game.dispose();
  const restored=createGame('signalzero',{savedState:saved});assert.deepEqual(restored.snapshot(),snapshot);restored.dispose();
  const bad=json(saved);bad.player.x=999;const fresh=createGame('signalzero',{savedState:bad});assert.equal(fresh.snapshot().turn,0);assert.match(fresh.root.textContent,/旧进度无法读取/);fresh.dispose();
  for(const alter of [s=>s.version=99,s=>s.resolve=NaN,s=>s.guards[0][0].dir='banana',s=>s.inventory.bait=-1,s=>s.explored[0]=[999],s=>s.switches=[true],s=>s.guards[1]=[],s=>s.hidden=true]){const malformed=json(saved);alter(malformed);assert.equal(rules.validate(malformed),null);}
});

test('pause freezes keyboard, screen controls, patrols and saves',()=>{
  let writes=0;const game=createGame('signalzero',{onSave:()=>writes++});const start=game.snapshot();const beforeWrites=writes;game.pause();
  action(game,'down');game.key('ArrowDown',true);game.tick(15);assert.deepEqual(game.snapshot(),start);assert.equal(writes,beforeWrites);
  game.resume();action(game,'down');assert.equal(game.snapshot().turn,1);game.dispose();
});

test('normal screen and keyboard actions cross all three floors, rescue a survivor, collect evidence and escape',()=>{
  let saved;const game=createGame('signalzero',{seed:10,onSave:value=>{saved=json(value);}});
  go(game,1,5);assert.equal(game.snapshot().badge,true);go(game,6,7);assert.equal(game.snapshot().caches[0],true);
  go(game,7,1);action(game,'interact');assert.equal(game.snapshot().archives[0],true);
  go(game,7,5);action(game,'interact');assert.equal(game.snapshot().switches[0],true);
  go(game,11,1);action(game,'interact');assert.equal(game.snapshot().floor,1);
  go(game,1,5);action(game,'interact');assert.equal(game.snapshot().pendingRescue,true);action(game,'rescue');assert.equal(game.snapshot().rescued,true);
  go(game,7,5);action(game,'interact');assert.equal(game.snapshot().archives[1],true);
  go(game,9,5);action(game,'interact');assert.equal(game.snapshot().switches[1],true);
  go(game,11,1);action(game,'interact');assert.equal(game.snapshot().floor,2);
  go(game,7,5);action(game,'interact');assert.equal(game.snapshot().switches[2],true);
  go(game,8,1);action(game,'interact');assert.equal(game.snapshot().archives[2],true);
  go(game,11,1);action(game,'interact');assert.equal(game.phase,'finished');assert.equal(game.snapshot().outcome,'truth');assert.equal(saved.outcome,'truth');assert.match(game.root.querySelector('[data-recap]').textContent,/双人证词/);
  const complete=game.snapshot();action(game,'down');assert.deepEqual(game.snapshot(),complete);game.dispose();
  const restored=createGame('signalzero',{savedState:saved});assert.equal(restored.phase,'finished');assert.deepEqual(restored.snapshot(),complete);assert.match(restored.root.textContent,/研究员获救/);restored.dispose();
});

test('story choices change the ending and being caught can cause a real failure',()=>{
  const s=rules.newState();s.floor=2;s.badge=true;s.switches=[true,true,true];s.archives=[true,false,false];s.player={x:11,y:1,dir:'right'};
  assert.equal(rules.step(s,'interact').outcome,'alone');s.archives[1]=true;assert.equal(rules.step(s,'interact').outcome,'witness');s.archives[2]=true;s.rescued=true;assert.equal(rules.step(s,'interact').outcome,'truth');
  const caught=rules.newState();caught.resolve=10;caught.player={x:9,y:2,dir:'right'};caught.guards[0][0]={x:10,y:2,dir:'left',route:0,mode:'chase',target:{x:9,y:2},stun:0,search:3};assert.equal(rules.step(caught,'wait').outcome,'silenced');
});
