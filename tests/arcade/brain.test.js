'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {createGame,Arcade}=require('./harness');
const rules=Arcade.rules.brain;
const metadata=require('../../Resources/Arcade/brain-catalog.json');
const click=(g,id)=>g.click('[data-action="'+id+'"]');
function type(g,value){const input=g.root.querySelector('input');input.value=value;input.dispatchEvent({type:'input'});click(g,'submit');}

test('brain catalog has 17 distinct playable registered games',()=>{
 assert.equal(metadata.length,17);assert.equal(new Set(metadata.map(g=>g.id)).size,17);
 for(const meta of metadata){assert.equal(meta.category,'脑力与纸牌');assert.ok(meta.instructions.length>10);const game=createGame(meta.id,{seed:19});assert.ok(Object.keys(game.snapshot()).length>0);assert.ok(game.root.querySelectorAll('button').length>0);game.dispose();}
});
test('memory flips, hides mismatches and completes all eight pairs',()=>{
 const g=createGame('memory',{seed:2}),cards=g.snapshot().cards;
 const mismatch=cards.findIndex(c=>c!==cards[0]);click(g,'card-0');click(g,'card-'+mismatch);assert.equal(g.snapshot().busy,true);g.tick(.8);assert.deepEqual(g.snapshot().open,[]);
 const groups={};cards.forEach((c,i)=>(groups[c]??=[]).push(i));for(const pair of Object.values(groups)){click(g,'card-'+pair[0]);click(g,'card-'+pair[1]);}
 assert.equal(g.snapshot().pairs,8);assert.equal(g.phase,'finished');assert.ok(g.score>0);
});
test('simon ignores showing input and accepts the real sequence',()=>{
 const g=createGame('simon',{seed:5});click(g,'color-0');assert.equal(g.snapshot().position,0);g.tick(1.2);const s=g.snapshot();assert.equal(s.phase,'input');click(g,'color-'+s.sequence[0]);assert.equal(g.score,100);g.tick(2.6);const next=g.snapshot();assert.equal(next.round,2);assert.equal(next.phase,'input');click(g,'color-'+((next.sequence[0]+1)%4));assert.equal(g.phase,'finished');assert.equal(g.snapshot().phase,'lost');
});
test('whackamole scores actual mole and settles after 30 active seconds',()=>{
 const g=createGame('whackamole',{seed:2});click(g,'hole-'+g.snapshot().mole);assert.equal(g.snapshot().hits,1);assert.equal(g.score,10);click(g,'hole-0');assert.equal(g.snapshot().misses,1);assert.equal(g.score,7);g.tick(32);assert.equal(g.phase,'finished');
});
test('reaction rejects false start, and measures a response to the signal',()=>{
 const early=createGame('reaction',{seed:1});click(early,'react');assert.equal(early.snapshot().phase,'false-start');assert.equal(early.phase,'finished');
 const g=createGame('reaction',{seed:1});g.tick(g.snapshot().delay+.1);assert.equal(g.snapshot().phase,'ready');g.tick(.2);click(g,'react');assert.equal(g.snapshot().phase,'done');assert.ok(g.snapshot().milliseconds>=200);assert.equal(g.phase,'finished');
});
test('stroop color answers win and three wrong colors lose',()=>{
 const g=createGame('stroop',{seed:3});for(let i=0;i<15;i++)click(g,'answer-'+g.snapshot().ink);assert.equal(g.snapshot().correct,15);assert.equal(g.phase,'finished');
 const lose=createGame('stroop',{seed:3});for(let i=0;i<3;i++)click(lose,'answer-'+((lose.snapshot().ink+1)%6));assert.equal(lose.snapshot().mistakes,3);assert.equal(lose.phase,'finished');
});
test('twentyfour safely parses arithmetic, rejects malicious and reused numbers',()=>{
 assert.equal(rules.evaluate24('(1+2+3)*4',[1,2,3,4]),24);
 assert.ok(Math.abs(rules.evaluate24('8/(3-8/3)',[3,3,8,8])-24)<1e-8);
 for(const expression of ['alert(24)','1+2+3+4+14','(1+2','1/(2-2)+3','4**3+2+1'])assert.throws(()=>rules.evaluate24(expression,[1,2,3,4]));
 assert.equal(rules.solve24([1,1,1,1]),null);
 const hands=new Set();for(let i=0;i<100;i++){const g=createGame('twentyfour',{seed:i*100000001}),s=g.snapshot(),solution=rules.solve24(s.numbers);hands.add(s.numbers.join(','));assert.ok(solution,'every selected hand must be solvable');type(g,solution);assert.equal(g.snapshot().solved,true);assert.equal(g.phase,'finished');}assert.equal(hands.size,10);
});
test('arithmetic validates typed integers and completes twenty real answers',()=>{
 const g=createGame('arithmetic',{seed:4});type(g,'nope');assert.equal(g.snapshot().correct,0);for(let i=0;i<20;i++)type(g,String(g.snapshot().answer));assert.equal(g.snapshot().correct,20);assert.equal(g.phase,'finished');
});
test('schulte penalizes wrong order and clears by ordered cell inputs',()=>{
 const g=createGame('schulte',{seed:6}),board=g.snapshot().board;click(g,'cell-'+board.indexOf(2));assert.equal(g.snapshot().mistakes,1);assert.equal(g.snapshot().next,1);for(let n=1;n<=25;n++)click(g,'cell-'+board.indexOf(n));assert.equal(g.snapshot().next,26);assert.equal(g.phase,'finished');
});
test('typing handles mistakes and ten submitted English words',()=>{
 const g=createGame('typing',{seed:3});type(g,'wrong');assert.equal(g.snapshot().mistakes,1);for(let i=0;i<10;i++)type(g,g.snapshot().word.toUpperCase());assert.equal(g.snapshot().index,10);assert.equal(g.phase,'finished');
});
test('scramble letter controls compose input and eight correct words complete',()=>{
 const g=createGame('scramble',{seed:8}),s=g.snapshot();assert.notEqual(s.letters.join(''),s.word);click(g,'letter-0');assert.equal(g.snapshot().answer,s.letters[0]);click(g,'clear');assert.equal(g.snapshot().answer,'');for(let i=0;i<8;i++)type(g,g.snapshot().word);assert.equal(g.snapshot().index,8);assert.equal(g.phase,'finished');
});
test('hangman reveals guessed letters, prevents repeats and wins',()=>{
 const g=createGame('hangman',{seed:1}),word=g.snapshot().word;click(g,'letter-'+word[0]);click(g,'letter-'+word[0]);assert.equal(g.snapshot().guessed.length,1);for(const c of new Set(word))click(g,'letter-'+c);assert.equal(g.snapshot().phase,'won');assert.equal(g.phase,'finished');
 const lose=createGame('hangman',{seed:2});for(const c of [...'ABCDEFGHIJKLMNOPQRSTUVWXYZ'].filter(c=>!lose.snapshot().word.includes(c)).slice(0,6))click(lose,'letter-'+c);assert.equal(lose.snapshot().phase,'lost');
});
test('mastermind duplicate-color feedback and real slot input solve',()=>{
 assert.deepEqual(JSON.parse(JSON.stringify(rules.mastermindFeedback([0,0,1,2],[0,1,0,0]))),{exact:1,misplaced:2});
 assert.deepEqual(JSON.parse(JSON.stringify(rules.mastermindFeedback([0,0,0,0],[1,1,1,1]))),{exact:0,misplaced:0});
 const g=createGame('mastermind',{seed:7}),secret=g.snapshot().secret;secret.forEach((c,i)=>{click(g,'slot-'+i);click(g,'color-'+c);});click(g,'submit');assert.equal(g.snapshot().history[0].exact,4);assert.equal(g.snapshot().phase,'won');
});
test('nim AI leaves multiples of four whenever a winning move exists',()=>{
 for(let seed=1;seed<=15;seed++){const g=createGame('nim',{seed}),before=g.snapshot().pile;assert.notEqual(before%4,0,'opening must allow the human to win');click(g,'take-1');const s=g.snapshot();assert.equal(s.moves,1);assert.ok(s.lastAI>=1&&s.lastAI<=3);assert.equal(s.pile,before-1-s.lastAI);if((before-1)%4!==0)assert.equal(s.pile%4,0);while(g.phase==='playing')click(g,'take-1');assert.equal(g.snapshot().pile,0);}
});
test('rps resolves each played round and ends a best-of-five match',()=>{
 const g=createGame('rps',{seed:13});let rounds=0;while(g.phase==='playing'&&rounds<100){click(g,'choice-'+(rounds%3));rounds++;}const s=g.snapshot();assert.equal(s.wins+s.losses+s.ties,rounds);assert.ok(s.wins===3||s.losses===3);assert.equal(g.phase,'finished');
});
test('higherlower draws a real next card and resolves chosen direction',()=>{
 const g=createGame('higherlower',{seed:4}),before=g.snapshot();click(g,'higher');const after=g.snapshot();assert.equal(after.previous,before.current);assert.equal(after.remaining,before.remaining-1);if(rules.rank(after.current)>rules.rank(before.current))assert.equal(after.streak,1);else assert.equal(after.phase,'lost');
});
test('golf only exposes column ends, moves adjacent ranks, and consumes stock',()=>{
 assert.equal(rules.golfLegal(0,1),true);assert.equal(rules.golfLegal(0,12),false);assert.equal(rules.golfLegal(2,15),false);
 let legalGame;for(let seed=1;seed<20;seed++){const g=createGame('golfsolitaire',{seed}),s=g.snapshot();if(s.columns.some(col=>rules.golfLegal(col.at(-1),s.waste))){legalGame=g;break;}g.dispose();}assert.ok(legalGame);const g=legalGame,s=g.snapshot();click(g,'card-0-0');assert.equal(g.snapshot().removed,0);const c=s.columns.findIndex(col=>rules.golfLegal(col.at(-1),s.waste));click(g,'card-'+c+'-4');assert.equal(g.snapshot().removed,1);assert.equal(g.snapshot().waste,s.columns[c][4]);click(g,'draw');assert.equal(g.snapshot().stock.length,s.stock.length-1);
});
test('pyramid exposure follows covered children and legal 13-point removal',()=>{
 assert.deepEqual(Array.from(rules.pyramidChildren(0)),[1,2]);assert.deepEqual(Array.from(rules.pyramidChildren(20)),[26,27]);assert.deepEqual(Array.from(rules.pyramidChildren(21)),[]);
 const removed=Array(28).fill(false);assert.equal(rules.pyramidExposed(15,removed),false);removed[21]=removed[22]=true;assert.equal(rules.pyramidExposed(15,removed),true);removed[15]=true;assert.equal(rules.pyramidExposed(15,removed),false);
 let g;for(let seed=1;seed<100;seed++){const candidate=createGame('pyramidsolitaire',{seed});if(candidate.snapshot().cards.slice(21).some(c=>rules.rank(c)===13)){g=candidate;break;}candidate.dispose();}assert.ok(g);const s=g.snapshot();click(g,'card-0');assert.equal(g.snapshot().selected,null);const king=s.cards.findIndex((c,i)=>i>=21&&rules.rank(c)===13);click(g,'card-'+king);assert.equal(g.snapshot().removed[king],true);click(g,'draw');assert.equal(g.snapshot().stock.length,23);assert.equal(g.snapshot().waste.length,1);
});
test('all brain games freeze during pause and dispose their input state',()=>{
 for(const meta of metadata){const g=createGame(meta.id,{seed:17});g.pause();const snapshot=g.snapshot();g.tick(5);for(const b of g.root.querySelectorAll('button'))g.click(b);assert.deepEqual(g.snapshot(),snapshot,meta.id+' must freeze');g.resume();g.dispose();assert.equal(g.root.children.length,0);assert.equal(g.phase,'disposed');}
});

test('nim starting positions all permit a perfect human strategy',()=>{for(let i=0;i<100;i++){const g=createGame('nim',{seed:i*100000001});assert.notEqual(g.snapshot().pile%4,0);while(g.phase==='playing')click(g,'take-'+(g.snapshot().pile%4));assert.equal(g.snapshot().phase,'won');}});

test('simon completes all ten progressively longer sequences',()=>{const g=createGame('simon',{seed:91823});for(let round=1;round<=10;round++){while(g.snapshot().phase==='showing')g.tick(.1);assert.equal(g.snapshot().round,round);const sequence=g.snapshot().sequence;for(const color of sequence)click(g,'color-'+color);}assert.equal(g.snapshot().phase,'won');assert.equal(g.phase,'finished');assert.equal(g.score,1000);});
test('pyramid removes actual exposed thirteen-point pairs through two clicks',()=>{
 let g,pair;for(let seed=1;seed<100&&!g;seed++){const candidate=createGame('pyramidsolitaire',{seed:seed*100003}),s=candidate.snapshot();for(let i=21;i<28;i++)for(let j=i+1;j<28;j++)if(rules.rank(s.cards[i])+rules.rank(s.cards[j])===13){g=candidate;pair=[i,j];break;}if(!g)candidate.dispose();}assert.ok(g);click(g,'card-'+pair[0]);assert.equal(g.snapshot().removed[pair[0]],false);click(g,'card-'+pair[1]);assert.equal(g.snapshot().removed[pair[0]],true);assert.equal(g.snapshot().removed[pair[1]],true);assert.equal(g.score,50);
});
