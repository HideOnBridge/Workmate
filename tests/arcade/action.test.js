'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const fs=require('node:fs');
const path=require('node:path');
const {createGame,Arcade}=require('./harness.js');
const catalog=JSON.parse(fs.readFileSync(path.join(__dirname,'../../Resources/Arcade/arcade-catalog.json'),'utf8'));
const press=(g,key)=>{g.key(key,true);g.key(key,false);};
function pointer(g,type,x,y){g.root.querySelector('canvas').dispatchEvent({type,clientX:x,clientY:y,pointerId:1});}

test('17 distinct arcade games have registered factories and complete Chinese metadata',()=>{
  assert.equal(catalog.length,17);assert.equal(new Set(catalog.map(x=>x.id)).size,17);
  for(const item of catalog){assert.ok(Arcade.ids().includes(item.id));assert.equal(item.category,'街机动作');assert.ok(item.instructions.length>20);}
});

for(const {id}of catalog)test(id+' freezes every simulation and input during pause, then disposes all controls',()=>{
  const g=createGame(id,{seed:83});g.tick(.1);g.pause();const frozen=g.snapshot();
  g.tick(5);press(g,'ArrowRight');press(g,' ');g.click(g.root.querySelector('button'));assert.deepEqual(g.snapshot(),frozen);
  g.resume();g.tick(.05);assert.equal(g.phase,'playing');g.dispose();assert.equal(g.phase,'disposed');assert.equal(g.root.children.length,0);
});

test('shared geometric rules handle touching rectangles and negative wrap boundaries',()=>{
  const r=Arcade.rules.action;assert.equal(r.overlap({x:0,y:0,w:10,h:10},{x:10,y:0,w:3,h:3}),false);
  assert.equal(r.overlap({x:0,y:0,w:10,h:10},{x:9,y:9,w:3,h:3}),true);assert.equal(r.wrap(-1,720),719);assert.equal(r.clamp(900,0,610),610);
});

test('snake turns, refuses reversal, and finishes when it reaches a wall',()=>{
  const g=createGame('snake',{seed:1});press(g,'ArrowLeft');g.tick(.17);assert.equal(g.snapshot().body[0].x,10);
  press(g,'ArrowUp');g.tick(.17);assert.equal(g.snapshot().body[0].y,7);g.tick(2);assert.equal(g.phase,'finished');g.dispose();
});

test('breakout responds to keyboard and pointer and actually removes bricks',()=>{
  const g=createGame('breakout');g.key('ArrowLeft',true);g.tick(.2);g.key('ArrowLeft',false);assert.ok(g.snapshot().paddle<305);
  pointer(g,'pointermove',700,300);assert.equal(g.snapshot().paddle,610);g.tick(2);assert.ok(g.snapshot().remaining<45);assert.ok(g.score>0);g.tick(60);assert.equal(g.phase,'finished');g.dispose();
});

test('pong moves the paddle and ends a real first-to-five match',()=>{
  const g=createGame('pong');g.key('ArrowUp',true);g.tick(.3);g.key('ArrowUp',false);assert.ok(g.snapshot().player<165);
  pointer(g,'pointermove',50,420);assert.equal(g.snapshot().player,330);g.tick(120);assert.equal(g.phase,'finished');const state=g.snapshot();assert.ok(state.own===5||state.other===5);g.dispose();
});

test('invaders advances bullets and registers actual enemy hits',()=>{
  const g=createGame('invaders',{seed:1});g.key(' ',true);g.tick(3);assert.ok(g.snapshot().enemies.length<32);assert.ok(g.score>0);g.key(' ',false);g.key('ArrowLeft',true);g.tick(.2);assert.ok(g.snapshot().x<360);g.dispose();
});

test('asteroids uses thrust, angular steering and finite-lifetime bullets',()=>{
  const g=createGame('asteroids',{seed:1});g.key('ArrowRight',true);g.key('ArrowUp',true);g.tick(.2);g.key('ArrowRight',false);g.key('ArrowUp',false);
  assert.ok(g.snapshot().ship.angle>-Math.PI/2);assert.ok(Math.abs(g.snapshot().ship.vx)>0);press(g,' ');assert.equal(g.snapshot().bullets.length,1);g.tick(1.5);assert.equal(g.snapshot().bullets.length,0);g.dispose();
});

test('flappy responds to taps, gravity and lower boundary collision',()=>{
  const g=createGame('flappy');pointer(g,'pointerdown',100,100);assert.equal(g.snapshot().vy,-265);g.tick(.2);assert.ok(g.snapshot().y<190);g.tick(3);assert.equal(g.phase,'finished');g.dispose();
});

test('runner jumps once from the ground, lands and loses to actual obstacles',()=>{
  const g=createGame('runner',{seed:1});press(g,' ');g.tick(.15);assert.ok(g.snapshot().y<340);const velocity=g.snapshot().vy;press(g,' ');assert.equal(g.snapshot().vy,velocity);
  g.tick(10);assert.equal(g.phase,'finished');assert.ok(g.snapshot().obstacles.length>0);assert.ok(g.score>0);g.dispose();
});

test('frogger enforces horizontal boundaries and loses lives to river water',()=>{
  const g=createGame('frogger');for(let i=0;i<30;i++)press(g,'ArrowLeft');assert.equal(g.snapshot().frog.x,0);
  // Move rapidly to the river at x=0; no raft covers this position at this time.
  for(let i=0;i<5;i++)press(g,'ArrowUp');g.tick(.05);assert.equal(g.snapshot().lives,2);assert.equal(g.snapshot().frog.y,9);g.dispose();
});

test('lander consumes fuel for thrust and an uncontrolled landing fails',()=>{
  const g=createGame('lander');g.key('ArrowUp',true);g.key('ArrowRight',true);g.tick(.5);g.key('ArrowUp',false);g.key('ArrowRight',false);assert.ok(g.snapshot().fuel<100);assert.ok(g.snapshot().ship.vx>40);g.tick(20);assert.equal(g.phase,'finished');assert.equal(g.snapshot().landed,false);g.dispose();
});

test('tanks turns, moves, fires and can lose after enemies navigate around cover',()=>{
  const g=createGame('tanks');g.key('ArrowDown',true);g.tick(.3);g.key('ArrowDown',false);assert.equal(g.snapshot().player.dir,1);assert.ok(g.snapshot().player.y>210);press(g,' ');assert.ok(g.snapshot().bullets.some(b=>!b.enemy));g.tick(60);assert.equal(g.phase,'finished');g.dispose();
});

test('tanks has a real six-enemy victory path with normal steering and shots',()=>{
  const g=createGame('tanks',{seed:1});
  // A deterministic player follows visible tank positions; no game state is changed by the test.
  for(let i=0;i<6000&&g.phase==='playing';i++){
    const state=g.snapshot(),player=state.player;
    const enemy=state.enemies.filter(e=>e.alive).sort((a,b)=>Math.min(Math.abs(a.x-player.x),Math.abs(a.y-player.y))-Math.min(Math.abs(b.x-player.x),Math.abs(b.y-player.y)))[0];
    const dx=enemy.x-player.x,dy=enemy.y-player.y;
    const key=Math.abs(dx)>Math.abs(dy)?(dx>0?'ArrowRight':'ArrowLeft'):(dy>0?'ArrowDown':'ArrowUp');
    g.key(key,true);g.tick(1/60);g.key(key,false);g.key(' ',true);g.tick(.1);
  }
  assert.equal(g.phase,'finished');assert.equal(g.score,600);assert.equal(g.snapshot().enemies.filter(e=>e.alive).length,0);assert.ok(g.snapshot().hp>0);g.dispose();
});

test('missile defense tracks pointer aim, detonates interceptors and loses unprotected cities',()=>{
  const g=createGame('missiledefense');pointer(g,'pointerdown',200,150);assert.equal(g.snapshot().aim.x,200);assert.equal(g.snapshot().interceptors.length,1);g.tick(.8);assert.ok(g.snapshot().explosions.length>0);g.tick(60);assert.equal(g.phase,'finished');assert.equal(g.snapshot().cities.filter(c=>c.alive).length,0);g.dispose();
});

test('bomber enforces stone walls, detonates bombs and damages the player',()=>{
  const g=createGame('bomber');press(g,'ArrowLeft');assert.equal(g.snapshot().player.x,1);press(g,' ');assert.equal(g.snapshot().bombs.length,1);g.tick(2.1);assert.equal(g.phase,'finished');assert.ok(g.snapshot().flames.length>0);g.dispose();
});

test('bomber start always provides a reachable corner outside its own blast',()=>{
  for(const seed of [1,7,99]){const g=createGame('bomber',{seed});press(g,' ');press(g,'ArrowRight');press(g,'ArrowRight');press(g,'ArrowDown');assert.deepEqual(g.snapshot().player,{x:3,y:2});g.tick(2.1);assert.equal(g.phase,'playing');g.dispose();}
});

test('rally switches lanes with boundaries and resolves real vehicle collisions',()=>{
  const g=createGame('rally',{seed:1});for(let i=0;i<4;i++)press(g,'ArrowLeft');assert.equal(g.snapshot().lane,0);press(g,'ArrowRight');assert.equal(g.snapshot().lane,1);g.tick(60);assert.equal(g.phase,'finished');assert.ok(g.snapshot().distance>0);assert.equal(g.snapshot().hp,0);g.dispose();
});

test('doodle movement, gravity and generated platforms form a reachable chain',()=>{
  const g=createGame('doodle');g.key('ArrowRight',true);g.tick(.2);g.key('ArrowRight',false);assert.ok(g.snapshot().player.x>360);assert.ok(g.snapshot().height>0);
  const platforms=g.snapshot().platforms;for(let i=1;i<platforms.length;i++){assert.ok(Math.abs(platforms[i].x-platforms[i-1].x)<=125);assert.equal(platforms[i-1].y-platforms[i].y,66);}g.dispose();
});

test('fishing deploys and retrieves the hook, awards fish and ends on time',()=>{
  const g=createGame('fishing',{seed:1});press(g,' ');g.tick(.1);assert.ok(g.snapshot().hook.y>85);press(g,' ');g.tick(.5);assert.equal(g.snapshot().mode,'idle');
  for(let i=0;i<30&&g.phase==='playing';i++){if(g.snapshot().mode==='idle')press(g,' ');g.tick(1);}
  assert.ok(g.snapshot().count>0);assert.ok(g.score>0);g.tick(65);assert.equal(g.phase,'finished');g.dispose();
});

test('minigolf changes aim and power, prevents mid-flight strokes and enforces eight strokes',()=>{
  const g=createGame('minigolf');press(g,'ArrowUp');assert.equal(g.snapshot().power,265);press(g,'ArrowLeft');assert.ok(g.snapshot().angle<-.35);press(g,' ');g.tick(.05);assert.ok(g.snapshot().ball.x>95);press(g,' ');assert.equal(g.snapshot().strokes,1);
  for(let i=0;i<8&&g.phase==='playing';i++){g.tick(8);if(g.phase==='playing')press(g,' ');}g.tick(8);assert.equal(g.phase,'finished');assert.equal(g.snapshot().strokes,8);g.dispose();
});

test('pinball launches only once per ball and counts three drains',()=>{
  const g=createGame('pinball');press(g,' ');assert.equal(g.snapshot().ready,false);g.tick(.1);assert.ok(g.snapshot().ball.y<350);const before=g.snapshot().ball.y;press(g,' ');assert.equal(g.snapshot().ball.y,before);
  for(let i=0;i<3&&g.phase==='playing';i++){g.tick(20);if(g.phase==='playing')press(g,' ');}g.tick(20);assert.equal(g.phase,'finished');assert.equal(g.snapshot().lives,0);g.dispose();
});

test('screen controls support long press and pointer cancellation without stuck keys',()=>{
  const g=createGame('breakout');const left=g.root.querySelector('button');left.dispatchEvent({type:'pointerdown',pointerId:2});g.tick(.4);assert.ok(g.snapshot().paddle<150);left.dispatchEvent({type:'pointercancel',pointerId:2});const x=g.snapshot().paddle;g.tick(.3);assert.equal(g.snapshot().paddle,x);
  left.dispatchEvent({type:'pointerdown',pointerId:3});g.pause();g.resume();const pausedX=g.snapshot().paddle;g.tick(.2);assert.equal(g.snapshot().paddle,pausedX);g.dispose();
});
