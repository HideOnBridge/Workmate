(function () {
  'use strict';
  const R = Arcade.rules.puzzles = {};
  const dirs = [[0,-1],[1,0],[0,1],[-1,0]];
  const clone = x => JSON.parse(JSON.stringify(x));
  function layout(api, note) {
    const stack = api.el('div', 'game-stack puzzle-pack');
    stack.append(api.el('p', 'game-note', note));
    const tools = api.el('div', 'game-toolbar');
    const board = api.el('div', 'game-grid puzzle-board');
    const info = api.el('p', 'game-note puzzle-info');
    stack.append(tools, board, info); api.root.append(stack);
    return { stack, tools, board, info };
  }
  function cells(api, board, width, height, handler) {
    board.style.gridTemplateColumns = `repeat(${width}, minmax(0, 1fr))`;
    const out = [];
    for (let i=0;i<width*height;i++) {
      const b = api.button('', () => handler(i), 'tile puzzle-cell');
      b.dataset.index = String(i);
      b.setAttribute('aria-label', `第 ${Math.floor(i/width)+1} 行，第 ${i%width+1} 列`);
      board.append(b); out.push(b);
    }
    return out;
  }
  function paint(button, text, classes = '') { button.textContent = text; button.className = 'tile puzzle-cell ' + classes; }
  function directions(api, tools, move) {
    [['↑',0,-1],['←',-1,0],['↓',0,1],['→',1,0]].forEach(([t,x,y]) => tools.append(api.button(t,()=>move(x,y),'choice')));
    api.onKey((key,down,event) => {
      if (!down) return;
      const d = {ArrowUp:[0,-1],w:[0,-1],W:[0,-1],ArrowRight:[1,0],d:[1,0],D:[1,0],ArrowDown:[0,1],s:[0,1],S:[0,1],ArrowLeft:[-1,0],a:[-1,0],A:[-1,0]}[key];
      if (d) { event.preventDefault?.(); move(...d); }
    });
  }

  // Sliding and merging are pure rules: every tile may merge only once per turn.
  R.mergeLine = function (line) {
    const values=line.filter(Boolean), out=[]; let score=0;
    for (let i=0;i<values.length;i++) {
      if (values[i]===values[i+1]) { const v=values[i]*2; out.push(v); score+=v; i++; }
      else out.push(values[i]);
    }
    while(out.length<line.length) out.push(0);
    return {line:out,score};
  };
  R.mergeMove = function (board, dx,dy) {
    const out=board.slice(); let score=0;
    for(let k=0;k<4;k++) {
      const ids=Array.from({length:4},(_,j)=>dy ? (dy>0?3-j:j)*4+k : k*4+(dx>0?3-j:j));
      const result=R.mergeLine(ids.map(i=>board[i])); score+=result.score;
      ids.forEach((id,j)=>out[id]=result.line[j]);
    }
    return {board:out,score,changed:out.some((v,i)=>v!==board[i])};
  };
  Arcade.register('merge2048', api => {
    const ui=layout(api,'方向键或下方箭头滑动。相同数字合并，合成 2048 获胜。');
    let board=Array(16).fill(0),score=0,moves=0;
    const buttons=cells(api,ui.board,4,4,()=>{}); ui.board.classList.add('merge-board');
    function spawn(){const empty=board.map((v,i)=>v?null:i).filter(v=>v!==null);if(empty.length)board[empty[api.int(0,empty.length-1)]]=api.random()<.9?2:4;}
    function render(){buttons.forEach((b,i)=>{paint(b,board[i]?String(board[i]):'',board[i]?'number-tile':'empty');b.dataset.value=String(board[i]);});ui.info.textContent=`已滑动 ${moves} 次 · 合并得分 ${score}`;api.score(score);api.status('合成 2048');}
    function move(dx,dy){const result=R.mergeMove(board,dx,dy);if(!result.changed)return;board=result.board;score+=result.score;moves++;spawn();render();if(board.includes(2048))api.end('合成 2048，挑战成功！',score);else if(!dirs.some(([x,y])=>R.mergeMove(board,x,y).changed))api.end('棋盘已满，下次继续挑战。',score);}
    directions(api,ui.tools,move);spawn();spawn();render();
    return {getState:()=>({board:board.slice(),score,moves})};
  });

  R.slide = function(board,index,width=4){const blank=board.indexOf(0);if(Math.abs(blank%width-index%width)+Math.abs(Math.floor(blank/width)-Math.floor(index/width))!==1)return board.slice();const out=board.slice();[out[blank],out[index]]=[out[index],out[blank]];return out;};
  Arcade.register('sliding15',api=>{
    const ui=layout(api,'点击空格旁的数字，把 1–15 按顺序排列。方向键移动空格。');
    let board=Array.from({length:16},(_,i)=>(i+1)%16),moves=0,last=-1;
    for(let n=0;n<140;n++){const blank=board.indexOf(0),choices=board.map((_,i)=>i).filter(i=>i!==last&&Math.abs(i%4-blank%4)+Math.abs(Math.floor(i/4)-Math.floor(blank/4))===1);const next=choices[api.int(0,choices.length-1)];last=blank;board=R.slide(board,next);}
    if(board.every((v,i)=>v===(i+1)%16))board=R.slide(board,14);
    const buttons=cells(api,ui.board,4,4,move);
    function render(){buttons.forEach((b,i)=>paint(b,board[i]?String(board[i]):'','number-tile '+(!board[i]?'empty':'')));ui.info.textContent=`已移动 ${moves} 步`;api.status('十五数码');}
    function move(i){const next=R.slide(board,i);if(next.every((v,j)=>v===board[j]))return;board=next;moves++;render();if(board.every((v,j)=>v===(j+1)%16))api.end('全部归位！',Math.max(100,3000-moves*10));}
    directions(api,ui.tools,(dx,dy)=>{const b=board.indexOf(0),x=b%4+dx,y=Math.floor(b/4)+dy;if(x>=0&&x<4&&y>=0&&y<4)move(y*4+x);});render();
    return {getState:()=>({board:board.slice(),moves,blank:board.indexOf(0)})};
  });

  function adjacent(index,width,height){const x=index%width,y=Math.floor(index/width),out=[];for(let dy=-1;dy<=1;dy++)for(let dx=-1;dx<=1;dx++)if((dx||dy)&&x+dx>=0&&x+dx<width&&y+dy>=0&&y+dy<height)out.push((y+dy)*width+x+dx);return out;}
  R.mineNumbers=(mines,width,height)=>Array.from({length:width*height},(_,i)=>mines.includes(i)?-1:adjacent(i,width,height).filter(n=>mines.includes(n)).length);
  Arcade.register('minesweeper',api=>{
    const ui=layout(api,'找出 10 颗地雷。首次翻开保证安全；切换插旗模式或右键标记。');
    let mines=[],numbers=[],revealed=Array(64).fill(false),flags=Array(64).fill(false),flagMode=false,started=false;
    const mode=api.button('模式：翻开',()=>{flagMode=!flagMode;render();},'choice');ui.tools.append(mode);
    const buttons=cells(api,ui.board,8,8,i=>act(i,false));
    buttons.forEach((b,i)=>api.on(b,'contextmenu',e=>{e.preventDefault();act(i,true);}));
    function render(){mode.textContent=flagMode?'模式：插旗':'模式：翻开';buttons.forEach((b,i)=>{paint(b,flags[i]?'⚑':revealed[i]?(numbers[i]===-1?'✹':numbers[i]||''):'',revealed[i]?'revealed mine-'+numbers[i]:flags[i]?'selected':'covered');b.setAttribute('aria-label',`第 ${Math.floor(i/8)+1} 行，第 ${i%8+1} 列，${flags[i]?'旗帜':revealed[i]?numbers[i]===-1?'地雷':`${numbers[i]} 颗相邻雷`:'未翻开'}`);});ui.info.textContent=`旗帜 ${flags.filter(Boolean).length}/10 · 安全格 ${revealed.filter((v,i)=>v&&numbers[i]!==-1).length}/54`;api.status(flagMode?'插旗模式':'翻开安全格');}
    function act(i,alternate){if(revealed[i])return;if(flagMode||alternate){flags[i]=!flags[i];render();return;}if(flags[i])return;if(!started){const safe=new Set([i,...adjacent(i,8,8)]);mines=api.shuffle(Array.from({length:64},(_,n)=>n).filter(n=>!safe.has(n))).slice(0,10);numbers=R.mineNumbers(mines,8,8);started=true;}if(numbers[i]===-1){mines.forEach(n=>revealed[n]=true);render();api.end('碰到地雷了，再试一次吧。',revealed.filter((v,n)=>v&&numbers[n]!==-1).length*10);return;}const queue=[i];while(queue.length){const n=queue.pop();if(revealed[n]||flags[n]||numbers[n]===-1)continue;revealed[n]=true;if(numbers[n]===0)queue.push(...adjacent(n,8,8));}render();const count=revealed.filter((v,n)=>v&&numbers[n]!==-1).length;api.score(count*10);if(count===54)api.end('全部安全格已找到！',1000);}
    api.onKey((key,down)=>{if(down&&key.toLowerCase()==='f'){flagMode=!flagMode;render();}});render();
    return {getState:()=>({mines:mines.slice(),numbers:numbers.slice(),revealed:revealed.slice(),flags:flags.slice(),flagMode,started})};
  });

  R.lightsToggle=function(board,index,width=5){const out=board.slice(),x=index%width,y=Math.floor(index/width),height=board.length/width;[[0,0],...dirs].forEach(([dx,dy])=>{if(x+dx>=0&&x+dx<width&&y+dy>=0&&y+dy<height){const n=(y+dy)*width+x+dx;out[n]=1-out[n];}});return out;};
  Arcade.register('lightsout',api=>{
    const ui=layout(api,'点击一个灯会切换它和上下左右的灯。把全部灯熄灭。每局均由可解步骤生成。');
    let board=Array(25).fill(0),moves=0;const scramble=api.shuffle(Array.from({length:25},(_,i)=>i)).slice(0,9);scramble.forEach(i=>board=R.lightsToggle(board,i));if(!board.some(Boolean))board=R.lightsToggle(board,12);
    const buttons=cells(api,ui.board,5,5,i=>{board=R.lightsToggle(board,i);moves++;render();if(!board.some(Boolean))api.end('所有灯都熄灭了！',Math.max(100,1500-moves*20));});
    function render(){buttons.forEach((b,i)=>paint(b,board[i]?'●':'○',board[i]?'light-on':'light-off'));ui.info.textContent=`操作 ${moves} 次 · 亮灯 ${board.filter(Boolean).length}/25`;api.status('熄灭全部灯');}render();
    return {getState:()=>({board:board.slice(),moves})};
  });

  R.sokobanMove=function(state,dx,dy){const out=clone(state),x=state.player%state.width,y=Math.floor(state.player/state.width),nx=x+dx,ny=y+dy;if(nx<0||nx>=state.width||ny<0||ny>=state.height)return {state:out,moved:false};const next=ny*state.width+nx;if(state.walls.includes(next))return {state:out,moved:false};const box=state.boxes.indexOf(next);if(box>=0){const tx=nx+dx,ty=ny+dy,target=ty*state.width+tx;if(tx<0||tx>=state.width||ty<0||ty>=state.height||state.walls.includes(target)||state.boxes.includes(target))return {state:out,moved:false};out.boxes[box]=target;}out.player=next;return {state:out,moved:true,pushed:box>=0};};
  Arcade.register('sokoban',api=>{
    const levels=[['#######','# . . #','# $ $ #','#  @  #','#     #','#######'],['#######','#  .  #','#  $  #','# .$@ #','#     #','#######'],['########','# .  . #','# $  $ #','#      #','#  @   #','########']];
    const ui=layout(api,'方向键推箱子，把所有箱子推到圆点上。箱子只能推动；可撤回或重置本关。');
    let level=0,state,moves=0,history=[],buttons=[],clearing=false;
    function load(){const rows=levels[level];state={width:rows[0].length,height:rows.length,walls:[],targets:[],boxes:[],player:0};rows.forEach((row,y)=>Array.from(row).forEach((v,x)=>{const i=y*state.width+x;if(v==='#')state.walls.push(i);if(v==='.')state.targets.push(i);if(v==='$')state.boxes.push(i);if(v==='@')state.player=i;}));history=[];clearing=false;ui.board.replaceChildren();buttons=cells(api,ui.board,state.width,state.height,()=>{});render();}
    function render(){buttons.forEach((b,i)=>paint(b,state.walls.includes(i)?'':i===state.player?'●':state.boxes.includes(i)?'▣':state.targets.includes(i)?'○':'',state.walls.includes(i)?'wall':state.boxes.includes(i)?(state.targets.includes(i)?'good':'box'):i===state.player?'player':''));ui.info.textContent=`第 ${level+1}/${levels.length} 关 · 累计 ${moves} 步 · 到位 ${state.boxes.filter(i=>state.targets.includes(i)).length}/${state.boxes.length}`;api.status('推箱子');}
    function move(dx,dy){if(clearing)return;const result=R.sokobanMove(state,dx,dy);if(!result.moved)return;history.push(clone(state));state=result.state;moves++;render();if(state.boxes.every(i=>state.targets.includes(i))){clearing=true;api.score((level+1)*500);if(level===levels.length-1)api.end('三关全部完成！',Math.max(500,2500-moves*10));else{ui.info.textContent+=' · 过关！';api.after(.7,()=>{level++;load();});}}}
    directions(api,ui.tools,move);ui.tools.append(api.button('撤回',()=>{if(history.length&&!clearing){state=history.pop();moves=Math.max(0,moves-1);render();}},'choice'),api.button('重置本关',()=>{if(!clearing)load();},'choice'));load();
    return {getState:()=>({...clone(state),level:level+1,moves,clearing})};
  });

  R.sudokuValid=function(board,index,value){const row=Math.floor(index/4),col=index%4;return !board.some((v,i)=>i!==index&&v===value&&(Math.floor(i/4)===row||i%4===col||(Math.floor(Math.floor(i/4)/2)===Math.floor(row/2)&&Math.floor((i%4)/2)===Math.floor(col/2))));};
  R.sudokuSolutions=function(input,limit=2){const board=input.slice();let count=0;function visit(){if(count>=limit)return;const i=board.indexOf(0);if(i<0){if(board.every((v,n)=>R.sudokuValid(board,n,v)))count++;return;}for(let v=1;v<=4;v++)if(R.sudokuValid(board,i,v)){board[i]=v;visit();board[i]=0;}}visit();return count;};
  Arcade.register('sudoku',api=>{
    const ui=layout(api,'迷你数独：每行、每列和每个 2×2 宫都包含 1–4。先选空格，再点数字或按数字键。');
    const symbols=api.shuffle([1,2,3,4]),base=[0,1,2,3,2,3,0,1,1,0,3,2,3,2,1,0],solution=base.map(v=>symbols[v]);
    const initial=solution.slice();for(const i of api.shuffle(Array.from({length:16},(_,n)=>n))){if(initial.filter(Boolean).length<=7)break;const v=initial[i];initial[i]=0;if(R.sudokuSolutions(initial)!==1)initial[i]=v;}
    let board=initial.slice(),selected=board.indexOf(0),moves=0;const buttons=cells(api,ui.board,4,4,i=>{if(!initial[i]){selected=i;render();}});
    function enter(value){if(selected<0||initial[selected])return;board[selected]=value;moves++;render();if(board.every(Boolean)&&board.every((v,i)=>R.sudokuValid(board,i,v)))api.end('数独完成，每一格都正确！',Math.max(100,1500-moves*15));}
    [1,2,3,4].forEach(n=>ui.tools.append(api.button(String(n),()=>enter(n),'choice')));ui.tools.append(api.button('清除',()=>enter(0),'choice'));
    function render(){buttons.forEach((b,i)=>{paint(b,board[i]||'',(initial[i]?'given ':'')+(selected===i?'selected ':'')+(board[i]&&!R.sudokuValid(board,i,board[i])?'bad':''));b.style.borderRightWidth=i%4===1?'3px':'';b.style.borderBottomWidth=Math.floor(i/4)===1?'3px':'';});ui.info.textContent=`已填写 ${board.filter(Boolean).length}/16 格 · 红色表示行、列或宫内重复`;api.status('迷你数独');}
    api.onKey((key,down)=>{if(!down)return;if(/^[1-4]$/.test(key))enter(Number(key));if(key==='Backspace'||key==='Delete'||key==='0')enter(0);});render();
    return {getState:()=>({board:board.slice(),initial:initial.slice(),solution:solution.slice(),selected,moves})};
  });

  R.nonogramClues=function(line){const out=[];let n=0;for(const v of [...line,0]){if(v)n++;else if(n){out.push(n);n=0;}}return out.length?out:[0];};
  R.nonogramSolved=function(board,solution,width=5){const height=board.length/width;for(let y=0;y<height;y++)if(R.nonogramClues(board.slice(y*width,y*width+width).map(v=>v===1?1:0)).join(',')!==R.nonogramClues(solution.slice(y*width,y*width+width)).join(','))return false;for(let x=0;x<width;x++)if(R.nonogramClues(Array.from({length:height},(_,y)=>board[y*width+x]===1?1:0)).join(',')!==R.nonogramClues(Array.from({length:height},(_,y)=>solution[y*width+x])).join(','))return false;return true;};
  Arcade.register('nonogram',api=>{
    const patterns=['0101011111111110111000100','0010001110111110010000100','1000101010001000101010001','0010001110111111101111111'];
    const solution=Array.from(patterns[api.int(0,patterns.length-1)],Number),ui=layout(api,'数字表示这一行/列中连续色块的长度，色块之间至少空一格。填出隐藏的 5×5 图案。');
    let board=Array(25).fill(0),markMode=false,moves=0;const mode=api.button('模式：填色',()=>{markMode=!markMode;render();},'choice');ui.tools.append(mode);
    ui.board.style.gridTemplateColumns='minmax(50px, 1fr) repeat(5, minmax(0, 1fr))';ui.board.append(api.el('span','nonogram-clue','↘'));
    for(let x=0;x<5;x++)ui.board.append(api.el('span','nonogram-clue',R.nonogramClues(Array.from({length:5},(_,y)=>solution[y*5+x])).join(' ')));
    const buttons=[];for(let y=0;y<5;y++){ui.board.append(api.el('span','nonogram-clue',R.nonogramClues(solution.slice(y*5,y*5+5)).join(' ')));for(let x=0;x<5;x++){const i=y*5+x,b=api.button('',()=>act(i,false),'tile puzzle-cell');b.dataset.index=String(i);b.setAttribute('aria-label',`第 ${y+1} 行，第 ${x+1} 列`);api.on(b,'contextmenu',e=>{e.preventDefault();act(i,true);});ui.board.append(b);buttons[i]=b;}}
    function act(i,alternate){const value=markMode||alternate?-1:1;board[i]=board[i]===value?0:value;moves++;render();if(R.nonogramSolved(board,solution))api.end('所有行列线索都满足，图案完成了！',Math.max(100,1500-moves*10));}
    function render(){mode.textContent=markMode?'模式：标空':'模式：填色';buttons.forEach((b,i)=>paint(b,board[i]===-1?'×':'',board[i]===1?'nonogram-filled':''));ui.info.textContent=`已填色 ${board.filter(v=>v===1).length} 格 · 右键可直接标记空格`;api.status('数织图案');}render();
    return {getState:()=>({board:board.slice(),solution:solution.slice(),markMode,moves})};
  });

  R.rotatePipe=mask=>((mask<<1)&15)|(mask>>3);
  R.pipeNetwork=function(board,width){const height=board.length/width,seen=new Set([0]),queue=[0];let leaks=0;board.forEach((mask,i)=>dirs.forEach(([dx,dy],d)=>{if(!(mask&(1<<d)))return;const x=i%width+dx,y=Math.floor(i/width)+dy,n=y*width+x;if(x<0||x>=width||y<0||y>=height||!(board[n]&(1<<((d+2)%4))))leaks++;}));while(queue.length){const i=queue.pop();dirs.forEach(([dx,dy],d)=>{const x=i%width+dx,y=Math.floor(i/width)+dy,n=y*width+x;if((board[i]&(1<<d))&&x>=0&&x<width&&y>=0&&y<height&&(board[n]&(1<<((d+2)%4)))&&!seen.has(n)){seen.add(n);queue.push(n);}});}return {connected:seen.size,leaks,solved:leaks===0&&seen.size===board.length,reachable:Array.from(seen)};};
  function spanningTree(width,height,api){const masks=Array(width*height).fill(0),seen=new Set([0]),stack=[0];while(stack.length){const i=stack[stack.length-1],x=i%width,y=Math.floor(i/width),choices=dirs.map(([dx,dy],d)=>({x:x+dx,y:y+dy,d})).filter(n=>n.x>=0&&n.x<width&&n.y>=0&&n.y<height&&!seen.has(n.y*width+n.x));if(!choices.length){stack.pop();continue;}const next=choices[api.int(0,choices.length-1)],n=next.y*width+next.x;masks[i]|=1<<next.d;masks[n]|=1<<((next.d+2)%4);seen.add(n);stack.push(n);}return masks;}
  Arcade.register('pipes',api=>{
    const ui=layout(api,'点击管道顺时针旋转。让全部管道连通，所有接口相互连接、没有泄漏。绿色为水源。');
    const solution=spanningTree(5,5,api);let board=solution.map(mask=>{for(let n=api.int(0,3);n>0;n--)mask=R.rotatePipe(mask);return mask;}),moves=0;if(R.pipeNetwork(board,5).solved)board[0]=R.rotatePipe(board[0]);
    const glyphs=['·','╵','╶','└','╷','│','┌','├','╴','┘','─','┴','┐','┤','┬','┼'];const buttons=cells(api,ui.board,5,5,i=>{board[i]=R.rotatePipe(board[i]);moves++;render();if(R.pipeNetwork(board,5).solved)api.end('水流贯通，所有管道连接成功！',Math.max(100,2500-moves*10));});
    function render(){const result=R.pipeNetwork(board,5);buttons.forEach((b,i)=>paint(b,glyphs[board[i]],'pipe-cell '+(result.reachable.includes(i)?'pipe-wet ':'')+(i===0?'source':'')));ui.info.textContent=`已连通 ${result.connected}/25 · 未接接口 ${result.leaks} · 旋转 ${moves} 次`;api.status('旋转管道');}render();
    return {getState:()=>({board:board.slice(),solution:solution.slice(),moves,...R.pipeNetwork(board,5)})};
  });

  R.mazeGenerate=(width,height,api)=>spanningTree(width,height,api);
  Arcade.register('maze',api=>{
    const ui=layout(api,'使用方向键或 WASD，从蓝色起点走到绿色出口。每一局的迷宫都会重新生成。');
    const width=11,height=9,passages=R.mazeGenerate(width,height,api),goal=width*height-1;let player=0,moves=0;const visited=new Set([0]);
    const buttons=cells(api,ui.board,width,height,i=>{const dx=i%width-player%width,dy=Math.floor(i/width)-Math.floor(player/width);if(Math.abs(dx)+Math.abs(dy)===1)move(dx,dy);});ui.board.classList.add('maze-board');
    function render(){buttons.forEach((b,i)=>{paint(b,i===player?'●':i===goal?'⚑':'','maze-cell '+(visited.has(i)?'visited ':'')+(i===player?'player ':''));['Top','Right','Bottom','Left'].forEach((side,d)=>b.style['border'+side+'Color']=(passages[i]&(1<<d))?'transparent':'var(--puzzle-wall, #64748b)');});ui.info.textContent=`已走 ${moves} 步 · 探索 ${visited.size}/${width*height}`;api.status('抵达绿色出口');}
    function move(dx,dy){const d=dirs.findIndex(v=>v[0]===dx&&v[1]===dy);if(d<0||!(passages[player]&(1<<d)))return;player+=dy*width+dx;moves++;visited.add(player);render();if(player===goal)api.end('找到出口，迷宫通过！',Math.max(100,2500-moves*5));}
    directions(api,ui.tools,move);render();return {getState:()=>({width,height,passages:passages.slice(),goal,player,moves,visited:Array.from(visited)})};
  });

  R.hanoiMove=function(towers,from,to){const out=towers.map(t=>t.slice());if(from===to||from<0||from>2||to<0||to>2||!out[from].length)return {towers:out,moved:false};const disk=out[from][out[from].length-1],top=out[to][out[to].length-1];if(top!==undefined&&top<disk)return {towers:out,moved:false};out[from].pop();out[to].push(disk);return {towers:out,moved:true};};
  Arcade.register('hanoi',api=>{
    const ui=layout(api,'先点起点柱，再点目标柱。一次只移动最上面的圆盘，大盘不能压在小盘上。全部移到右柱即可。');
    let count=4,towers=[],selected=-1,moves=0;ui.board.className='hanoi-board game-row';
    const pegs=Array.from({length:3},(_,i)=>{const b=api.button('',()=>choose(i),'hanoi-peg');b.setAttribute('aria-label',`第 ${i+1} 根柱子`);ui.board.append(b);return b;});
    [3,4,5].forEach(n=>ui.tools.append(api.button(`${n} 个圆盘`,()=>{count=n;reset();},'choice')));
    function reset(){towers=[Array.from({length:count},(_,i)=>count-i),[],[]];selected=-1;moves=0;render();}
    function choose(i){if(selected<0){if(towers[i].length)selected=i;render();return;}if(selected===i){selected=-1;render();return;}const result=R.hanoiMove(towers,selected,i);if(!result.moved){ui.info.textContent='大圆盘不能放在小圆盘上。选择另一根柱子。';return;}towers=result.towers;moves++;selected=-1;render();if(towers[2].length===count)api.end(`汉诺塔完成！理论最少 ${2**count-1} 步。`,Math.max(100,2000-(moves-(2**count-1))*25));}
    function render(){pegs.forEach((b,i)=>{b.replaceChildren();b.className='hanoi-peg '+(selected===i?'selected':'');b.append(api.el('span','muted',`${i+1} 号柱`));const pile=api.el('div','hanoi-pile');for(const disk of towers[i]){const el=api.el('span','hanoi-disk',String(disk));el.style.width=`${35+disk*12}%`;el.style.background=`hsl(${190+disk*25} 65% 52%)`;pile.append(el);}b.append(pile);});ui.info.textContent=`${count} 个盘 · 已移动 ${moves} 步 · 最少 ${2**count-1} 步`;api.status('汉诺塔');}
    api.onKey((key,down)=>{if(down&&/^[1-3]$/.test(key))choose(Number(key)-1);});reset();return {getState:()=>({towers:towers.map(t=>t.slice()),selected,moves,count})};
  });

  R.pegMoves=function(board){const out=[];board.forEach((v,i)=>{if(v!==1)return;const x=i%7,y=Math.floor(i/7);dirs.forEach(([dx,dy])=>{const nx=x+dx*2,ny=y+dy*2,mid=(y+dy)*7+x+dx,to=ny*7+nx;if(nx>=0&&nx<7&&ny>=0&&ny<7&&board[mid]===1&&board[to]===0)out.push({from:i,over:mid,to});});});return out;};
  Arcade.register('pegsolitaire',api=>{
    const ui=layout(api,'先选一颗棋子，再点隔着一颗棋子的空位，跳过的棋子会被移除。尽量只留下最后一颗。');
    let board=Array.from({length:49},(_,i)=>{const x=i%7,y=Math.floor(i/7);return (x>=2&&x<=4)||(y>=2&&y<=4)?i===24?0:1:null;}),selected=-1,moves=0;const history=[];
    const buttons=cells(api,ui.board,7,7,choose);ui.tools.append(api.button('撤回一步',()=>{if(history.length){board=history.pop();moves--;selected=-1;render();}},'choice'));
    function choose(i){if(board[i]===1){selected=selected===i?-1:i;render();return;}const move=R.pegMoves(board).find(m=>m.from===selected&&m.to===i);if(!move)return;history.push(board.slice());board[move.from]=0;board[move.over]=0;board[move.to]=1;moves++;selected=-1;render();const left=board.filter(v=>v===1).length;api.score((32-left)*30);if(left===1)api.end('只留一颗，独立钻石完成！',2000);else if(!R.pegMoves(board).length)api.end(`没有可跳的棋子了，剩余 ${left} 颗。`,(32-left)*30);}
    function render(){const legal=R.pegMoves(board).filter(m=>m.from===selected).map(m=>m.to);buttons.forEach((b,i)=>{paint(b,board[i]===1?'●':board[i]===0?'○':'',board[i]===null?'invisible':selected===i?'selected':legal.includes(i)?'good':'');b.disabled=board[i]===null;});ui.info.textContent=`剩余 ${board.filter(v=>v===1).length} 颗 · 已跳 ${moves} 步`;api.status('独立钻石');}render();
    return {getState:()=>({board:board.slice(),selected,moves,legal:R.pegMoves(board)})};
  });

  const eight=Array.from({length:9},(_,i)=>[i%3-1,Math.floor(i/3)-1]).filter(([x,y])=>x||y);
  R.reversiFlips=function(board,index,side){if(board[index])return [];const flips=[],x=index%8,y=Math.floor(index/8);for(const [dx,dy]of eight){let nx=x+dx,ny=y+dy,line=[];while(nx>=0&&nx<8&&ny>=0&&ny<8&&board[ny*8+nx]===3-side){line.push(ny*8+nx);nx+=dx;ny+=dy;}if(line.length&&nx>=0&&nx<8&&ny>=0&&ny<8&&board[ny*8+nx]===side)flips.push(...line);}return flips;};
  R.reversiMoves=(board,side)=>board.map((_,i)=>i).filter(i=>R.reversiFlips(board,i,side).length);
  Arcade.register('reversi',api=>{
    const ui=layout(api,'你执黑棋，电脑执白棋。落子夹住对方棋子即可翻转；小圆点为可下位置。无合法落子自动跳过。');
    let board=Array(64).fill(0),turn=1,thinking=false,moves=0;board[27]=board[36]=2;board[28]=board[35]=1;
    const buttons=cells(api,ui.board,8,8,i=>{if(turn===1&&!thinking&&R.reversiFlips(board,i,1).length){place(i,1);advance(2);}});ui.board.classList.add('reversi-board');
    function place(i,side){for(const n of R.reversiFlips(board,i,side))board[n]=side;board[i]=side;moves++;}
    function finish(){const black=board.filter(v=>v===1).length,white=board.filter(v=>v===2).length;render();api.end(`黑棋 ${black} : 白棋 ${white}，${black>white?'你赢了！':black===white?'平局。':'电脑获胜。'}`,black*10+(black>white?800:0));}
    function advance(next){const available=R.reversiMoves(board,next);if(!available.length){if(!R.reversiMoves(board,3-next).length){finish();return;}next=3-next;ui.info.textContent='无合法落子，自动跳过。';}turn=next;thinking=turn===2;render();if(thinking)api.after(.35,()=>{const choices=R.reversiMoves(board,2);if(!choices.length){advance(1);return;}let best=-Infinity,ids=[];for(const i of choices){const x=i%8,y=Math.floor(i/8),corner=(x===0||x===7)&&(y===0||y===7),near=(x<=1||x>=6)&&(y<=1||y>=6)&&!corner;const value=R.reversiFlips(board,i,2).length+(corner?60:0)+(x===0||x===7||y===0||y===7?8:0)-(near?15:0);if(value>best){best=value;ids=[i];}else if(value===best)ids.push(i);}place(ids[api.int(0,ids.length-1)],2);thinking=false;advance(1);});}
    function render(){const legal=turn===1?R.reversiMoves(board,1):[];buttons.forEach((b,i)=>paint(b,board[i]?'●':legal.includes(i)?'·':'',board[i]===1?'stone-black':board[i]===2?'stone-white':'reversi-empty'));const black=board.filter(v=>v===1).length,white=board.filter(v=>v===2).length;ui.info.textContent=`黑 ${black} : 白 ${white} · ${thinking?'电脑思考中…':'轮到你落子'}`;api.score(black*10);api.status(thinking?'白棋思考中':'你执黑棋');}render();
    return {getState:()=>({board:board.slice(),turn,thinking,moves,legal:R.reversiMoves(board,turn)})};
  });

  R.lineWinner=function(board,width,height,length){for(let y=0;y<height;y++)for(let x=0;x<width;x++){const side=board[y*width+x];if(!side)continue;for(const [dx,dy]of [[1,0],[0,1],[1,1],[1,-1]]){let n=1;while(n<length&&x+dx*n>=0&&x+dx*n<width&&y+dy*n>=0&&y+dy*n<height&&board[(y+dy*n)*width+x+dx*n]===side)n++;if(n===length)return side;}}return 0;};
  R.connectDrop=function(board,column,side){const out=board.slice();if(column<0||column>=7)return {board:out,index:-1};for(let row=5;row>=0;row--)if(!out[row*7+column]){out[row*7+column]=side;return {board:out,index:row*7+column};}return {board:out,index:-1};};
  function connectValue(board){let value=0;for(let y=0;y<6;y++)for(let x=0;x<7;x++)for(const[dx,dy]of [[1,0],[0,1],[1,1],[1,-1]]){const line=[];for(let n=0;n<4;n++){const nx=x+dx*n,ny=y+dy*n;if(nx<0||nx>=7||ny<0||ny>=6)break;line.push(board[ny*7+nx]);}if(line.length!==4)continue;const a=line.filter(v=>v===2).length,b=line.filter(v=>v===1).length;if(!b)value+=[0,1,8,70,100000][a];if(!a)value-=[0,1,10,90,100000][b];}for(let y=0;y<6;y++)value+=board[y*7+3]===2?4:board[y*7+3]===1?-4:0;return value;}
  R.connectBest=function(board){function search(b,depth,side,alpha,beta){const winner=R.lineWinner(b,7,6,4);if(winner)return winner===2?100000+depth:-100000-depth;if(!depth||b.every(Boolean))return connectValue(b);let best=side===2?-Infinity:Infinity;for(const c of [3,2,4,1,5,0,6]){const next=R.connectDrop(b,c,side);if(next.index<0)continue;const value=search(next.board,depth-1,3-side,alpha,beta);if(side===2){best=Math.max(best,value);alpha=Math.max(alpha,best);}else{best=Math.min(best,value);beta=Math.min(beta,best);}if(beta<=alpha)break;}return best;}let best=-Infinity,column=-1;for(const c of [3,2,4,1,5,0,6]){const next=R.connectDrop(board,c,2);if(next.index<0)continue;const value=search(next.board,3,1,-Infinity,Infinity);if(value>best){best=value;column=c;}}return column;};
  Arcade.register('connect4',api=>{
    const ui=layout(api,'你是蓝色，电脑是橙色。点任意一列落子，横、竖或斜向先连成四颗获胜。');let board=Array(42).fill(0),thinking=false,moves=0;
    const buttons=cells(api,ui.board,7,6,i=>play(i%7));ui.board.classList.add('connect-board');
    function outcome(){const winner=R.lineWinner(board,7,6,4);if(winner){api.end(winner===1?'四子连线，你赢了！':'电脑连成四子，再挑战一局吧。',winner===1?1500:100);return true;}if(board.every(Boolean)){api.end('棋盘已满，双方平局。',700);return true;}return false;}
    function play(column){if(thinking)return;const next=R.connectDrop(board,column,1);if(next.index<0)return;board=next.board;moves++;render();if(outcome())return;thinking=true;render();api.after(.3,()=>{const c=R.connectBest(board),result=R.connectDrop(board,c,2);if(result.index>=0){board=result.board;moves++;}thinking=false;render();outcome();});}
    function render(){buttons.forEach((b,i)=>paint(b,'●',board[i]===1?'disc-human':board[i]===2?'disc-ai':'disc-empty'));ui.info.textContent=`共 ${moves} 手 · ${thinking?'电脑思考中…':'点击列放入蓝色棋子'}`;api.status(thinking?'电脑思考中':'四子棋 · 你先手');}render();
    return {getState:()=>({board:board.slice(),thinking,moves,winner:R.lineWinner(board,7,6,4)})};
  });

  function gomokuValue(board,index,side){const x=index%9,y=Math.floor(index/9);let score=0;for(const[dx,dy]of[[1,0],[0,1],[1,1],[1,-1]]){let count=1,open=0;for(const sign of[-1,1]){let nx=x+dx*sign,ny=y+dy*sign;while(nx>=0&&nx<9&&ny>=0&&ny<9&&board[ny*9+nx]===side){count++;nx+=dx*sign;ny+=dy*sign;}if(nx>=0&&nx<9&&ny>=0&&ny<9&&!board[ny*9+nx])open++;}if(count>=5)score+=1000000;else if(open)score+=[0,1,15,140,1800][count]*(open===2?3:1);}return score;}
  R.gomokuBest=function(board){const choices=board.map((v,i)=>v?-1:i).filter(i=>i>=0);let best=-Infinity,index=-1;for(const i of choices){const attack=gomokuValue(board,i,2),defense=gomokuValue(board,i,1);const value=attack>=1000000?100000000: defense>=1000000?10000000:attack+defense*.95-Math.abs(i%9-4)*.2-Math.abs(Math.floor(i/9)-4)*.2;if(value>best){best=value;index=i;}}return index;};
  Arcade.register('gomoku',api=>{
    const ui=layout(api,'你执黑棋先行，与电脑轮流落子。横、竖、斜任一方向先连成五颗棋子即可获胜。');let board=Array(81).fill(0),thinking=false,moves=0;
    const buttons=cells(api,ui.board,9,9,play);ui.board.classList.add('gomoku-board');
    function outcome(){const winner=R.lineWinner(board,9,9,5);if(winner){api.end(winner===1?'五子连珠，你赢了！':'电脑连成五子，再来一局吧。',winner===1?1800:100);return true;}if(board.every(Boolean)){api.end('棋盘已满，平局。',800);return true;}return false;}
    function play(i){if(thinking||board[i])return;board[i]=1;moves++;render();if(outcome())return;thinking=true;render();api.after(.3,()=>{const n=R.gomokuBest(board);if(n>=0){board[n]=2;moves++;}thinking=false;render();outcome();});}
    function render(){buttons.forEach((b,i)=>paint(b,board[i]?'●':'',board[i]===1?'stone-black':board[i]===2?'stone-white':''));ui.info.textContent=`第 ${moves+1} 手 · ${thinking?'电脑思考中…':'轮到黑棋'}`;api.status(thinking?'电脑思考中':'五子棋 · 你执黑');}render();
    return {getState:()=>({board:board.slice(),thinking,moves,winner:R.lineWinner(board,9,9,5)})};
  });

  function boxEdges(index){const x=index%3,y=Math.floor(index/3);return [y*3+x,(y+1)*3+x,12+y*4+x,12+y*4+x+1];}
  R.dotsClaim=function(edges,owners,index,side){const out=edges.slice(),boxes=owners.slice();if(index<0||index>=24||out[index])return {edges:out,owners:boxes,captured:0,valid:false};out[index]=side;let captured=0;for(let i=0;i<9;i++)if(!boxes[i]&&boxEdges(i).every(n=>out[n])){boxes[i]=side;captured++;}return {edges:out,owners:boxes,captured,valid:true};};
  Arcade.register('dotsboxes',api=>{
    const ui=layout(api,'你是蓝色，与电脑轮流连一条边。补上方格的最后一条边即可占领并再走一次，方格多者胜。');
    let edges=Array(24).fill(0),owners=Array(9).fill(0),turn=1,thinking=false,moves=0;ui.board.className='dots-board';const edgeButtons=[],boxLabels=[];
    for(let y=0;y<7;y++)for(let x=0;x<7;x++){if(!(x%2)&&!(y%2))ui.board.append(api.el('span','dots-point','●'));else if(x%2&&y%2){const i=Math.floor(y/2)*3+Math.floor(x/2),b=api.el('span','dots-box');boxLabels[i]=b;ui.board.append(b);}else{const horizontal=y%2===0,i=horizontal?(y/2)*3+Math.floor(x/2):12+Math.floor(y/2)*4+x/2;const b=api.button(horizontal?'━':'┃',()=>{if(turn===1&&!thinking)act(i,1);},'dots-edge');b.dataset.index=String(i);b.setAttribute('aria-label',`连接第 ${i+1} 条边`);edgeButtons[i]=b;ui.board.append(b);}}
    function act(i,side){const result=R.dotsClaim(edges,owners,i,side);if(!result.valid)return;edges=result.edges;owners=result.owners;moves++;if(owners.every(Boolean)){thinking=false;render();const human=owners.filter(v=>v===1).length;api.end(`你占领 ${human} 格，电脑 ${9-human} 格，${human>=5?'你赢了！':'电脑获胜。'}`,human*150+(human>=5?500:0));return;}turn=result.captured?side:3-side;thinking=turn===2;render();if(thinking)api.after(.35,ai);}
    function ai(){const legal=edges.map((v,i)=>v?-1:i).filter(i=>i>=0),capturing=legal.filter(i=>R.dotsClaim(edges,owners,i,2).captured>0);let options=capturing;if(!options.length){options=legal.filter(i=>!owners.some((v,b)=>!v&&boxEdges(b).includes(i)&&boxEdges(b).filter(n=>edges[n]).length===2));if(!options.length)options=legal;}act(options[api.int(0,options.length-1)],2);}
    function render(){edgeButtons.forEach((b,i)=>b.className='dots-edge '+(edges[i]===1?'human':edges[i]===2?'ai':'free'));boxLabels.forEach((b,i)=>{b.textContent=owners[i]===1?'你':owners[i]===2?'AI':'';b.className='dots-box '+(owners[i]===1?'human':owners[i]===2?'ai':'');});const human=owners.filter(v=>v===1).length,aiCount=owners.filter(v=>v===2).length;ui.info.textContent=`你 ${human} : 电脑 ${aiCount} · ${thinking?'电脑连线中…':'轮到你连线'}`;api.score(human*150);api.status(thinking?'电脑连线中':'点格棋');}render();
    return {getState:()=>({edges:edges.slice(),owners:owners.slice(),turn,thinking,moves})};
  });

  R.floodFill=function(board,width,color){const out=board.slice(),old=board[0],seen=new Set([0]),queue=[0];while(queue.length){const i=queue.pop(),x=i%width,y=Math.floor(i/width);out[i]=color;for(const[dx,dy]of dirs){const nx=x+dx,ny=y+dy,n=ny*width+nx;if(nx>=0&&nx<width&&ny>=0&&ny<board.length/width&&!seen.has(n)&&board[n]===old){seen.add(n);queue.push(n);}}}return out;};
  Arcade.register('flood',api=>{
    const colors=['#ec6578','#e9a13c','#76ad51','#36a7b4','#6979d9','#af72c9'],names=['红','橙','绿','青','蓝','紫'];
    const ui=layout(api,'从左上角开始染色，选择一种颜色吞并相邻同色区域。30 步内把整张棋盘染成一种颜色。');let board=Array.from({length:64},()=>api.int(0,5)),moves=0;const buttons=cells(api,ui.board,8,8,()=>{});
    colors.forEach((color,i)=>{const b=api.button(names[i],()=>{if(i===board[0])return;board=R.floodFill(board,8,i);moves++;render();if(board.every(v=>v===board[0]))api.end('全部染成一种颜色！',1000+(30-moves)*50);else if(moves>=30)api.end('步数用完了，再试一次吧。',regionSize()*10);},'choice flood-choice');b.style.background=color;b.setAttribute('aria-label',`染成${names[i]}色`);ui.tools.append(b);});
    function regionSize(){const marked=R.floodFill(board,8,-1);return marked.filter(v=>v===-1).length;}
    function render(){buttons.forEach((b,i)=>{paint(b,i===0?'★':'','flood-cell');b.style.background=colors[board[i]];b.setAttribute('aria-label',`第 ${Math.floor(i/8)+1} 行，第 ${i%8+1} 列，${names[board[i]]}色`);});const covered=regionSize();ui.info.textContent=`剩余 ${30-moves} 步 · 已连通 ${covered}/64 格`;api.score(covered*10);api.status('色彩洪流');}render();
    return {getState:()=>({board:board.slice(),moves,covered:regionSize(),limit:30})};
  });

  function orientation(a,b,c){return (b.x-a.x)*(c.y-a.y)-(b.y-a.y)*(c.x-a.x);}
  R.segmentsCross=function(a,b,c,d){const o1=orientation(a,b,c),o2=orientation(a,b,d),o3=orientation(c,d,a),o4=orientation(c,d,b),eps=.001;if(o1*o2<-eps&&o3*o4<-eps)return true;function on(p,q,r){return Math.abs(orientation(p,q,r))<eps&&r.x>=Math.min(p.x,q.x)-eps&&r.x<=Math.max(p.x,q.x)+eps&&r.y>=Math.min(p.y,q.y)-eps&&r.y<=Math.max(p.y,q.y)+eps;}return on(a,b,c)||on(a,b,d)||on(c,d,a)||on(c,d,b);};
  R.untangleCrossings=function(nodes,edges){const crossed=[];for(let i=0;i<edges.length;i++)for(let j=i+1;j<edges.length;j++){const a=edges[i],b=edges[j],shared=a.find(n=>b.includes(n));if(shared!==undefined){const p=nodes[shared],u=nodes[a.find(n=>n!==shared)],v=nodes[b.find(n=>n!==shared)];if(Math.abs(orientation(p,u,v))<.001&&(u.x-p.x)*(v.x-p.x)+(u.y-p.y)*(v.y-p.y)>.001)crossed.push([i,j]);continue;}if(R.segmentsCross(nodes[a[0]],nodes[a[1]],nodes[b[0]],nodes[b[1]]))crossed.push([i,j]);}return crossed;};
  Arcade.register('untangle',api=>{
    const ui=layout(api,'拖动圆点，让所有线段不再交叉。也可点下方数字选择圆点，再用方向键微调。红线表示交叉。');ui.board.remove();
    const {canvas,ctx,width,height}=api.canvas(640,360);ui.stack.append(canvas,ui.info);canvas.classList.add('untangle-canvas');canvas.setAttribute('aria-label','解开绳结棋盘，拖动节点或使用数字选择和方向键');
    const solution=Array.from({length:8},(_,i)=>({x:width/2+150*Math.cos(i*Math.PI/4),y:height/2+140*Math.sin(i*Math.PI/4)}));let nodes=api.shuffle(solution).map(p=>({...p}));const edges=Array.from({length:8},(_,i)=>[i,(i+1)%8]);for(let i=2;i<=6;i++)edges.push([0,i]);if(!R.untangleCrossings(nodes,edges).length)[nodes[1],nodes[4]]=[nodes[4],nodes[1]];let selected=0,dragging=false,moves=0,finished=false;
    const selectors=[];for(let i=0;i<8;i++){const b=api.button(String(i+1),()=>{selected=i;render();},'choice');selectors.push(b);ui.tools.append(b);}
    function position(event){const r=canvas.getBoundingClientRect();return {x:(event.clientX-r.left)*width/r.width,y:(event.clientY-r.top)*height/r.height};}
    api.on(canvas,'pointerdown',event=>{const p=position(event);let nearest=-1,distance=30;nodes.forEach((n,i)=>{const d=Math.hypot(n.x-p.x,n.y-p.y);if(d<distance){nearest=i;distance=d;}});if(nearest<0)return;selected=nearest;dragging=true;if(canvas.setPointerCapture)canvas.setPointerCapture(event.pointerId);render();});
    api.on(canvas,'pointermove',event=>{if(!dragging)return;const p=position(event);nodes[selected]={x:Math.max(22,Math.min(width-22,p.x)),y:Math.max(22,Math.min(height-22,p.y))};render();});
    api.on(canvas,'pointerup',()=>{if(dragging){dragging=false;moves++;check();}});api.on(canvas,'pointercancel',()=>{dragging=false;render();});
    function check(){render();const overlap=nodes.some((a,i)=>nodes.some((b,j)=>j>i&&Math.hypot(a.x-b.x,a.y-b.y)<25));if(!finished&&!overlap&&!R.untangleCrossings(nodes,edges).length){finished=true;api.end('线条全部解开了！',Math.max(100,2000-moves*10));}}
    function render(){const crossings=R.untangleCrossings(nodes,edges),bad=new Set(crossings.flat());ctx.clearRect(0,0,width,height);ctx.lineWidth=3;edges.forEach(([a,b],i)=>{ctx.strokeStyle=bad.has(i)?'#ed6a7b':'#50bfa6';ctx.beginPath();ctx.moveTo(nodes[a].x,nodes[a].y);ctx.lineTo(nodes[b].x,nodes[b].y);ctx.stroke();});nodes.forEach((n,i)=>{ctx.fillStyle=i===selected?'#e7a746':'#557ad5';ctx.beginPath();ctx.arc(n.x,n.y,15,0,Math.PI*2);ctx.fill();ctx.fillStyle='#fff';ctx.font='bold 14px sans-serif';ctx.textAlign='center';ctx.textBaseline='middle';ctx.fillText(String(i+1),n.x,n.y);});selectors.forEach((b,i)=>b.className='choice '+(selected===i?'selected':''));ui.info.textContent=`交叉 ${crossings.length} 处 · 移动 ${moves} 次`;api.status('解开绳结');}
    api.onKey((key,down,event)=>{if(!down)return;if(/^[1-8]$/.test(key)){selected=Number(key)-1;render();return;}const d={ArrowUp:[0,-12],ArrowDown:[0,12],ArrowLeft:[-12,0],ArrowRight:[12,0]}[key];if(d){event.preventDefault?.();nodes[selected].x=Math.max(22,Math.min(width-22,nodes[selected].x+d[0]));nodes[selected].y=Math.max(22,Math.min(height-22,nodes[selected].y+d[1]));moves++;check();}});render();
    return {getState:()=>({nodes:nodes.map(n=>({...n})),edges:edges.map(e=>e.slice()),selected,moves,crossings:R.untangleCrossings(nodes,edges).length})};
  });

  R.knightMoves=function(index,visited,width=6){const x=index%width,y=Math.floor(index/width),height=visited.length/width;return [[1,2],[2,1],[-1,2],[-2,1],[1,-2],[2,-1],[-1,-2],[-2,-1]].map(([dx,dy])=>[x+dx,y+dy]).filter(([nx,ny])=>nx>=0&&nx<width&&ny>=0&&ny<height&&!visited[ny*width+nx]).map(([nx,ny])=>ny*width+nx);};
  Arcade.register('knighttour',api=>{
    const ui=layout(api,'让骑士按「日」字移动，不重复地踏遍全部 36 格。绿色格为合法下一步，提示会选择后续出口较少的一格。');let path=[0],board=Array(36).fill(0);board[0]=1;
    const buttons=cells(api,ui.board,6,6,move);ui.tools.append(api.button('提示一步',()=>{const choices=R.knightMoves(path[path.length-1],board);if(!choices.length)return;choices.sort((a,b)=>{const aa=board.slice(),bb=board.slice();aa[a]=1;bb[b]=1;return R.knightMoves(a,aa).length-R.knightMoves(b,bb).length;});move(choices[0]);},'choice'),api.button('撤回',()=>{if(path.length>1){board[path.pop()]=0;render();}},'choice'));
    function move(i){if(!R.knightMoves(path[path.length-1],board).includes(i))return;path.push(i);board[i]=path.length;render();api.score(path.length*30);if(path.length===36)api.end('骑士走遍了棋盘！',2000);else if(!R.knightMoves(i,board).length)api.end(`骑士无路可走，已走过 ${path.length}/36 格。`,path.length*30);}
    function render(){const current=path[path.length-1],legal=R.knightMoves(current,board);buttons.forEach((b,i)=>paint(b,i===current?'♞':board[i]||'',i===current?'selected':board[i]?'visited':legal.includes(i)?'good':''));ui.info.textContent=`已走过 ${path.length}/36 格 · 可选下一步 ${legal.length} 个`;api.status('骑士巡游');}render();
    return {getState:()=>({board:board.slice(),path:path.slice(),current:path[path.length-1],legal:R.knightMoves(path[path.length-1],board)})};
  });
})();
