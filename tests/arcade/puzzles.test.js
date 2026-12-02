'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const {createGame,Arcade}=require('./harness.js');
const R=Arcade.rules.puzzles;
const catalog=require('../../Resources/Arcade/puzzle-catalog.json');
const cell=(game,i)=>game.root.querySelector(`[data-index="${i}"]`);
const button=(game,text)=>game.root.querySelectorAll('button').find(b=>b.textContent===text);
const plain=value=>JSON.parse(JSON.stringify(value));

test('all 18 puzzle games load independent playable sessions and obey pause/dispose',()=>{
  assert.equal(catalog.length,18);assert.equal(new Set(catalog.map(g=>g.id)).size,18);
  for(const metadata of catalog){
    assert.equal(metadata.category,'益智棋盘');assert.ok(metadata.instructions.length>20);
    const game=createGame(metadata.id,{seed:11});assert.equal(game.phase,'playing',metadata.id);
    assert.ok(Object.keys(game.snapshot()).length>=2,metadata.id);assert.ok(game.root.children.length,metadata.id);
    const before=game.snapshot();game.pause();game.key('ArrowRight',true);game.root.querySelectorAll('button').forEach(b=>game.click(b));game.tick(1);
    assert.deepEqual(game.snapshot(),before,metadata.id+' pause guards all input');
    game.dispose();assert.equal(game.phase,'disposed');assert.equal(game.root.children.length,0);
  }
});

test('2048 merges once per tile, blocks unchanged turns, and real arrow input spawns a tile',()=>{
  assert.deepEqual(plain(R.mergeLine([2,2,2,2])),{line:[4,4,0,0],score:8});
  assert.deepEqual(plain(R.mergeLine([2,2,4,0])),{line:[4,4,0,0],score:4});
  const board=[2,4,8,16,4,8,16,32,8,16,32,64,16,32,64,128];assert.equal(R.mergeMove(board,-1,0).changed,false);
  const game=createGame('merge2048',{seed:1}),before=game.snapshot();
  const direction=[[0,-1,'ArrowUp'],[1,0,'ArrowRight'],[0,1,'ArrowDown'],[-1,0,'ArrowLeft']].find(([x,y])=>R.mergeMove(before.board,x,y).changed);
  game.key(direction[2],true);const after=game.snapshot();assert.equal(after.moves,1);assert.notDeepEqual(after.board,before.board);
  assert.equal(after.board.reduce((a,b)=>a+b,0)-before.board.reduce((a,b)=>a+b,0)===2||after.board.reduce((a,b)=>a+b,0)-before.board.reduce((a,b)=>a+b,0)===4,true);game.dispose();
});

test('15 puzzle only accepts adjacent cells and has reachable permutation parity',()=>{
  const game=createGame('sliding15',{seed:2}),before=game.snapshot(),blank=before.blank;
  const wrong=before.board.findIndex((_,i)=>Math.abs(i%4-blank%4)+Math.abs(Math.floor(i/4)-Math.floor(blank/4))>1);game.click(cell(game,wrong));assert.equal(game.snapshot().moves,0);
  const target=before.board.findIndex((_,i)=>Math.abs(i%4-blank%4)+Math.abs(Math.floor(i/4)-Math.floor(blank/4))===1);game.click(cell(game,target));assert.equal(game.snapshot().blank,target);assert.equal(game.snapshot().board[blank],before.board[target]);
  const values=before.board.filter(Boolean);let inversions=0;for(let i=0;i<15;i++)for(let j=i+1;j<15;j++)if(values[i]>values[j])inversions++;assert.equal((inversions+4-Math.floor(blank/4))%2,1);game.dispose();
});

test('minesweeper first click opens a safe region, flags protect cells, and safe reveal wins',()=>{
  const game=createGame('minesweeper',{seed:5});game.click(cell(game,27));let state=game.snapshot();assert.equal(state.started,true);assert.equal(state.mines.length,10);assert.equal(state.numbers[27],0);assert.ok(state.revealed[27]);
  const hidden=state.revealed.findIndex((v,i)=>!v&&!state.mines.includes(i));game.key('f',true);game.click(cell(game,hidden));assert.equal(game.snapshot().flags[hidden],true);game.key('f',true);game.click(cell(game,hidden));assert.equal(game.snapshot().revealed[hidden],false);
  game.key('f',true);game.click(cell(game,hidden));game.key('f',true);
  state=game.snapshot();for(let i=0;i<64;i++)if(!state.mines.includes(i))game.click(cell(game,i));assert.equal(game.phase,'finished');assert.equal(game.score,1000);game.dispose();
});

test('minesweeper mine ends a session and adjacency respects board edges',()=>{
  assert.deepEqual(plain(R.mineNumbers([0],3,3)),[-1,1,0,1,1,0,0,0,0]);const game=createGame('minesweeper',{seed:5});game.click(cell(game,27));game.click(cell(game,game.snapshot().mines[0]));assert.equal(game.phase,'finished');game.dispose();
});

function solveLights(board){
  const rows=board.map((v,i)=>{const vector=Array(25).fill(0);for(let j=0;j<25;j++)vector[j]=R.lightsToggle(Array(25).fill(0),j)[i];return [...vector,v];});
  const pivots=[];let row=0;for(let col=0;col<25;col++){let pivot=rows.findIndex((r,i)=>i>=row&&r[col]);if(pivot<0)continue;[rows[row],rows[pivot]]=[rows[pivot],rows[row]];for(let r=0;r<25;r++)if(r!==row&&rows[r][col])for(let c=col;c<=25;c++)rows[r][c]^=rows[row][c];pivots[row]=col;row++;}
  for(let r=row;r<25;r++)assert.equal(rows[r][25],0,'generated board is solvable');const answer=Array(25).fill(0);pivots.forEach((col,r)=>answer[col]=rows[r][25]);return answer;
}
test('lights out generated state is solvable and actual clicks produce win',()=>{
  const initial=Array(25).fill(0),toggle=R.lightsToggle(initial,0);assert.equal(toggle.filter(Boolean).length,3);assert.deepEqual(plain(R.lightsToggle(toggle,0)),initial);
  const game=createGame('lightsout',{seed:10}),answer=solveLights(game.snapshot().board);answer.forEach((v,i)=>{if(v)game.click(cell(game,i));});assert.equal(game.phase,'finished');assert.equal(game.snapshot().board.filter(Boolean).length,0);game.dispose();
});

function solveSokoban(state){
  const key=s=>s.player+':'+s.boxes.slice().sort((a,b)=>a-b).join(','),queue=[{state,path:[]}],seen=new Set([key(state)]);
  for(let q=0;q<queue.length&&q<50000;q++){const current=queue[q];if(current.state.boxes.every(i=>current.state.targets.includes(i)))return current.path;for(const [dx,dy,k]of[[0,-1,'ArrowUp'],[1,0,'ArrowRight'],[0,1,'ArrowDown'],[-1,0,'ArrowLeft']]){const result=R.sokobanMove(current.state,dx,dy),id=key(result.state);if(result.moved&&!seen.has(id)){seen.add(id);queue.push({state:result.state,path:[...current.path,k]});}}}
  throw new Error('Sokoban level not solvable');
}
test('sokoban rejects wall pushes, supports undo, and all three authored levels are solvable by normal input',()=>{
  const game=createGame('sokoban',{seed:1}),start=game.snapshot();game.key('ArrowUp',true);assert.equal(game.snapshot().moves,1);game.click(button(game,'撤回'));assert.deepEqual(game.snapshot().boxes,start.boxes);assert.equal(game.snapshot().player,start.player);
  for(let level=1;level<=3;level++){const state=game.snapshot();assert.equal(state.level,level);for(const key of solveSokoban(state))game.key(key,true);if(level<3){assert.equal(game.snapshot().clearing,true);game.tick(.8);}}assert.equal(game.phase,'finished');game.dispose();
  const state={width:3,height:3,player:4,boxes:[1],targets:[0],walls:[0,2]};assert.equal(R.sokobanMove(state,0,-1).moved,false);
});

test('mini sudoku puzzle has exactly one solution; actual entry detects conflict and wins',()=>{
  const game=createGame('sudoku',{seed:3}),state=game.snapshot();assert.equal(R.sudokuSolutions(state.initial),1);assert.ok(state.initial.filter(Boolean).length>=7);const empty=state.initial.indexOf(0);game.click(cell(game,empty));
  const row=Math.floor(empty/4),duplicate=state.board.slice(row*4,row*4+4).find(Boolean);if(duplicate){game.key(String(duplicate),true);assert.equal(cell(game,empty).classList.contains('bad'),true);}
  state.initial.forEach((v,i)=>{if(!v){game.click(cell(game,i));game.key(String(state.solution[i]),true);}});assert.equal(game.phase,'finished');assert.deepEqual(game.snapshot().board,state.solution);game.dispose();
});

test('nonogram clues retain separated runs; fill and empty markers are distinct; pattern can be solved',()=>{
  assert.deepEqual(plain(R.nonogramClues([1,1,0,1,0])),[2,1]);assert.deepEqual(plain(R.nonogramClues([0,0,0])),[0]);
  const game=createGame('nonogram',{seed:8}),state=game.snapshot(),empty=state.solution.indexOf(0);assert.equal(state.solution.length,25);game.click(button(game,'模式：填色'));game.click(cell(game,empty));assert.equal(game.snapshot().board[empty],-1);game.click(button(game,'模式：标空'));state.solution.forEach((v,i)=>{if(v)game.click(cell(game,i));});assert.equal(game.phase,'finished');game.dispose();
});
test('nonogram accepts any valid solution matching all shown clues, including an alternative pattern',()=>{
  const target=Array.from('1000101010001000101010001',Number),alternative=Array.from('1010001010000011001001001',Number);assert.notDeepEqual(target,alternative);assert.equal(R.nonogramSolved(alternative,target),true);assert.equal(R.nonogramSolved(Array(25).fill(0),target),false);
  let game;for(let seed=1;seed<1000;seed++){const candidate=createGame('nonogram',{seed});if(candidate.snapshot().solution.join('')===target.join('')){game=candidate;break;}candidate.dispose();}assert.ok(game);alternative.forEach((v,i)=>{if(v)game.click(cell(game,i));});assert.equal(game.phase,'finished');game.dispose();
});

test('pipes rotate four times to identity and every generated network has an actual no-leak solution',()=>{
  for(let mask=0;mask<16;mask++){let rotated=mask;for(let i=0;i<4;i++)rotated=R.rotatePipe(rotated);assert.equal(rotated,mask);}
  const game=createGame('pipes',{seed:9}),state=game.snapshot();assert.equal(R.pipeNetwork(state.solution,5).solved,true);assert.equal(state.solved,false);
  state.board.forEach((value,i)=>{let n=0;while(value!==state.solution[i]&&n++<4){game.click(cell(game,i));value=R.rotatePipe(value);}});assert.equal(game.phase,'finished');assert.equal(game.snapshot().leaks,0);assert.equal(game.snapshot().connected,25);game.dispose();
});

test('maze is a connected perfect maze and route to goal succeeds through normal keyboard input',()=>{
  const game=createGame('maze',{seed:3}),state=game.snapshot(),queue=[[0,[]]],seen=new Set([0]);let path;const directions=[[0,-1,'ArrowUp'],[1,0,'ArrowRight'],[0,1,'ArrowDown'],[-1,0,'ArrowLeft']];
  for(let q=0;q<queue.length;q++){const[i,route]=queue[q];if(i===state.goal)path=route;directions.forEach(([dx,dy,k],d)=>{if(!(state.passages[i]&(1<<d)))return;const n=i+dy*state.width+dx;if(!seen.has(n)){seen.add(n);queue.push([n,[...route,k]]);}});}
  assert.equal(seen.size,state.width*state.height);assert.equal(state.passages.reduce((total,mask)=>total+mask.toString(2).replaceAll('0','').length,0)/2,state.width*state.height-1);
  game.key('ArrowUp',true);assert.equal(game.snapshot().moves,0);path.forEach(k=>game.key(k,true));assert.equal(game.phase,'finished');assert.equal(game.snapshot().player,state.goal);game.dispose();
});

test('hanoi forbids large disk over small and solves four disks in minimum 15 moves',()=>{
  assert.equal(R.hanoiMove([[3,2],[1],[]],0,1).moved,false);assert.deepEqual(plain(R.hanoiMove([[2,1],[],[]],0,2).towers),[[2],[],[1]]);
  const game=createGame('hanoi',{seed:1});function solve(n,from,to,spare){if(!n)return;solve(n-1,from,spare,to);game.key(String(from+1),true);game.key(String(to+1),true);solve(n-1,spare,to,from);}solve(4,0,2,1);assert.equal(game.phase,'finished');assert.equal(game.snapshot().moves,15);assert.deepEqual(game.snapshot().towers,[[],[],[4,3,2,1]]);game.dispose();
});

test('peg solitaire legal jump removes only the middle peg and undo restores board',()=>{
  const game=createGame('pegsolitaire',{seed:1}),state=game.snapshot();assert.equal(state.board.filter(v=>v===1).length,32);const move=state.legal[0];game.click(cell(game,move.from));assert.ok(cell(game,move.to).classList.contains('good'));game.click(cell(game,move.to));let after=game.snapshot();assert.equal(after.board.filter(v=>v===1).length,31);assert.equal(after.board[move.over],0);assert.equal(after.board[move.to],1);game.click(button(game,'撤回一步'));assert.deepEqual(game.snapshot().board,state.board);game.dispose();
});

test('reversi flips bracketed discs and computer makes a legal response after human move',()=>{
  const game=createGame('reversi',{seed:1}),before=game.snapshot();assert.equal(before.legal.length,4);const i=before.legal[0],flips=R.reversiFlips(before.board,i,1);assert.equal(flips.length,1);game.click(cell(game,i));let state=game.snapshot();assert.equal(state.thinking,true);assert.equal(state.board.filter(v=>v===1).length,4);game.tick(.4);state=game.snapshot();assert.equal(state.thinking,false);assert.equal(state.turn,1);assert.equal(state.board.filter(Boolean).length,6);game.dispose();
  const board=Array(64).fill(0);board[3]=1;board[1]=board[2]=2;assert.deepEqual(plain(R.reversiFlips(board,0,1)),[1,2]);assert.equal(R.reversiFlips(board,8,1).length,0);
});

test('connect four has gravity, computer replies, detects diagonals and blocks immediate opponent win',()=>{
  const game=createGame('connect4',{seed:1});game.click(cell(game,0));assert.equal(game.snapshot().board[35],1);assert.equal(game.snapshot().thinking,true);game.tick(.4);assert.equal(game.snapshot().board.filter(Boolean).length,2);assert.equal(game.snapshot().thinking,false);game.dispose();
  const threat=Array(42).fill(0);threat[35]=threat[36]=threat[37]=1;assert.equal(R.connectBest(threat),3);
  const diagonal=Array(42).fill(0);[35,29,23,17].forEach(i=>diagonal[i]=2);assert.equal(R.lineWinner(diagonal,7,6,4),2);assert.equal(R.connectDrop(Array(42).fill(1),3,2).index,-1);
});

test('gomoku computer takes winning move and blocks five-in-a-row; real game responds',()=>{
  const game=createGame('gomoku',{seed:1});game.click(cell(game,40));assert.equal(game.snapshot().board[40],1);game.tick(.4);assert.equal(game.snapshot().board.filter(Boolean).length,2);assert.equal(game.snapshot().thinking,false);game.dispose();
  const threat=Array(81).fill(0);[0,1,2,3].forEach(i=>threat[i]=1);assert.equal(R.gomokuBest(threat),4);const winning=Array(81).fill(0);[9,10,11,12].forEach(i=>winning[i]=2);assert.equal(R.gomokuBest(winning),13);
  [0,10,20,30,40].forEach(i=>winning[i]=1);assert.equal(R.lineWinner(winning,9,9,5),1);
});

test('dots and boxes closing side captures a box and grants extra turn; computer actually responds',()=>{
  const edges=Array(24).fill(0),owners=Array(9).fill(0);edges[0]=edges[3]=edges[12]=1;const result=R.dotsClaim(edges,owners,13,2);assert.equal(result.captured,1);assert.equal(result.owners[0],2);assert.equal(R.dotsClaim(result.edges,result.owners,13,1).valid,false);
  const game=createGame('dotsboxes',{seed:3});game.click(cell(game,0));assert.equal(game.snapshot().edges[0],1);assert.equal(game.snapshot().turn,2);game.tick(.4);assert.equal(game.snapshot().edges.filter(Boolean).length,2);assert.equal(game.snapshot().turn,1);game.dispose();
});

test('flood fill changes only connected old-color cells and real color choice expands region',()=>{
  assert.deepEqual(plain(R.floodFill([0,0,1,0,1,1,1,1,0],3,2)),[2,2,1,2,1,1,1,1,0]);
  const game=createGame('flood',{seed:4}),before=game.snapshot();const names=['红','橙','绿','青','蓝','紫'],next=before.board[1]!==before.board[0]?before.board[1]:before.board[8]!==before.board[0]?before.board[8]:(before.board[0]+1)%6;game.click(button(game,names[next]));const after=game.snapshot();assert.equal(after.board[0],next);assert.equal(after.moves,1);assert.ok(after.covered>=before.covered);game.click(button(game,names[next]));assert.equal(game.snapshot().moves,1);game.dispose();
});

test('untangle detects proper crossings and collinear overlap; actual drag and keyboard update nodes',()=>{
  assert.equal(R.segmentsCross({x:0,y:0},{x:2,y:2},{x:0,y:2},{x:2,y:0}),true);assert.equal(R.segmentsCross({x:0,y:0},{x:4,y:0},{x:2,y:0},{x:5,y:0}),true);assert.equal(R.segmentsCross({x:0,y:0},{x:1,y:0},{x:2,y:0},{x:3,y:0}),false);
  const game=createGame('untangle',{seed:7}),before=game.snapshot();assert.ok(before.crossings>0);game.key('ArrowRight',true);assert.equal(game.snapshot().nodes[0].x,before.nodes[0].x+12);assert.equal(game.snapshot().moves,1);
  const canvas=game.root.querySelector('canvas'),node=game.snapshot().nodes[1];canvas.dispatchEvent({type:'pointerdown',clientX:node.x,clientY:node.y,pointerId:1});canvas.dispatchEvent({type:'pointermove',clientX:node.x+20,clientY:node.y+10,pointerId:1});canvas.dispatchEvent({type:'pointerup',pointerId:1});assert.equal(game.snapshot().selected,1);assert.equal(game.snapshot().nodes[1].x,node.x+20);assert.equal(game.snapshot().moves,2);game.dispose();
});
test('untangle rejects overlapping edges from a shared node and a valid planar arrangement wins by dragging',()=>{
  assert.equal(R.untangleCrossings([{x:0,y:0},{x:1,y:0},{x:2,y:0}],[[0,1],[0,2]]).length,1);
  assert.equal(R.untangleCrossings([{x:0,y:0},{x:1,y:0},{x:-1,y:0}],[[0,1],[0,2]]).length,0);
  const game=createGame('untangle',{seed:7}),canvas=game.root.querySelector('canvas');
  for(let i=0;i<8&&game.phase==='playing';i++){const node=game.snapshot().nodes[i],target={x:320+110*Math.cos(i*Math.PI/4),y:180+100*Math.sin(i*Math.PI/4)};canvas.dispatchEvent({type:'pointerdown',clientX:node.x,clientY:node.y,pointerId:1});canvas.dispatchEvent({type:'pointermove',clientX:target.x,clientY:target.y,pointerId:1});canvas.dispatchEvent({type:'pointerup',pointerId:1});}
  assert.equal(game.phase,'finished');assert.equal(game.snapshot().crossings,0);game.dispose();
});

test('knight tour permits only L-shaped unvisited moves and hint/undo use normal rules',()=>{
  const game=createGame('knighttour',{seed:1}),before=game.snapshot();assert.deepEqual(before.legal.slice().sort((a,b)=>a-b),[8,13]);game.click(cell(game,1));assert.equal(game.snapshot().path.length,1);game.click(cell(game,8));assert.equal(game.snapshot().path.length,2);assert.equal(game.snapshot().board[8],2);game.click(button(game,'撤回'));assert.deepEqual(game.snapshot().board,before.board);game.click(button(game,'提示一步'));assert.equal(game.snapshot().path.length,2);assert.ok(before.legal.includes(game.snapshot().current));game.dispose();
});
test('reversi, connect four, gomoku and dots/boxes play complete matches with autonomous opponents',()=>{
  for(const id of ['reversi','connect4','gomoku','dotsboxes']){
    const game=createGame(id,{seed:5});for(let n=0;n<200&&game.phase==='playing';n++){const state=game.snapshot();let target;if(id==='reversi')target=state.legal[0];if(id==='connect4')target=state.board.findIndex((v,i)=>i<7&&!v);if(id==='gomoku')target=state.board.indexOf(0);if(id==='dotsboxes')target=state.edges.indexOf(0);if(target>=0)game.click(cell(game,target));game.tick(1);}
    assert.equal(game.phase,'finished',id+' must finish a legal match');assert.ok(Number.isFinite(game.score));game.dispose();
  }
});
test('knight hints can complete all 36 unique squares from the initial position',()=>{
  const game=createGame('knighttour',{seed:1});for(let n=0;n<36&&game.phase==='playing';n++)game.click(button(game,'提示一步'));assert.equal(game.phase,'finished');assert.equal(game.snapshot().path.length,36);assert.equal(new Set(game.snapshot().path).size,36);assert.equal(game.score,2000);game.dispose();
});
