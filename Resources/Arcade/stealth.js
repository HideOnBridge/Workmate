(function () {
  'use strict';
  const W = 13, H = 9, VERSION = 1;
  const DIRECTIONS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };
  const ARROWS = { up: '↑', down: '↓', left: '←', right: '→' };
  const FLOORS = [
    { name: 'B3 · 接收层', story: '广播里传来你自己的声音：“不要相信楼上的出口。”你只有一张空白工牌。',
      rows: ['#############', '#P..#..A...X#', '#...D.......#', '#..H#..#....#', '#...#..#....#', '#K..#..S....#', '#...#..#....#', '#.....C.....#', '#############'],
      route: [[9,3],[10,3],[11,3],[11,4],[11,5],[10,5],[9,5],[8,5],[8,4],[8,3]] },
    { name: 'B2 · 观察层', story: '隔离室里还有一个人。他说档案被拆成三份，而电梯只认得事故前的授权。',
      rows: ['#############', '#P.....#...X#', '#.###..#.#..#', '#..H#..D.#..#', '#...#....#..#', '#R..#..A.S..#', '#...#..#....#', '#...........#', '#############'],
      route: [[10,3],[11,3],[11,4],[11,5],[11,6],[11,7],[10,7],[10,6],[10,5],[10,4]] },
    { name: 'B1 · 发射层', story: '城市的灯光就在防爆窗外。发射器仍在循环播放“实验未结束”。你必须决定带什么走。',
      rows: ['#############', '#P..#...A..X#', '#...#..#.#..#', '#H..D..#....#', '#...#..#.#..#', '#B..#..S.#..#', '#...#....#..#', '#.....C.....#', '#############'],
      route: [[8,3],[9,3],[10,3],[11,3],[11,4],[11,5],[11,6],[11,7],[10,7],[9,7],[8,7],[8,6],[8,5],[8,4]] }
  ];
  const clone = value => JSON.parse(JSON.stringify(value));
  const distance = (a, b) => Math.abs(a.x - b.x) + Math.abs(a.y - b.y);
  const tile = (floor, x, y) => FLOORS[floor]?.rows[y]?.[x] || '#';
  const point = (x, y) => ({x, y});
  const inBounds = p => Number.isInteger(p?.x) && Number.isInteger(p?.y) && p.x >= 0 && p.x < W && p.y >= 0 && p.y < H;
  const walkable = (state, floor, x, y) => tile(floor, x, y) !== '#' && (tile(floor, x, y) !== 'D' || state.badge);
  function los(state, floor, from, to) {
    if (!inBounds(from) || !inBounds(to)) return false;
    let x = from.x, y = from.y;
    const dx = Math.abs(to.x - x), dy = Math.abs(to.y - y), sx = x < to.x ? 1 : -1, sy = y < to.y ? 1 : -1;
    let error = dx - dy;
    while (x !== to.x || y !== to.y) {
      const beforeX = x, beforeY = y, twice = 2 * error;
      if (twice > -dy) { error -= dy; x += sx; }
      if (twice < dx) { error += dx; y += sy; }
      if (x !== beforeX && y !== beforeY && (!walkable(state, floor, x, beforeY) || !walkable(state, floor, beforeX, y))) return false;
      if ((x !== to.x || y !== to.y) && !walkable(state, floor, x, y)) return false;
    }
    return true;
  }
  function visibleCells(state) {
    const result = [], radius = state.flashlight && state.charge > 0 ? 6 : 3;
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      if (distance(state.player, point(x,y)) <= radius && los(state, state.floor, state.player, point(x,y))) result.push(y * W + x);
    }
    return result;
  }
  function reveal(state) {
    const known = new Set(state.explored[state.floor]);
    for (const cell of visibleCells(state)) known.add(cell);
    state.explored[state.floor] = [...known].sort((a,b) => a-b);
  }
  function newState() {
    const state = { version: VERSION, floor: 0, turn: 0, player: {x:1,y:1,dir:'right'}, stamina: 6, resolve: 100, stress: 0,
      inventory: {bait:3,sedative:2,battery:2,medkit:1}, flashlight: false, charge: 18, sneak: false, hidden: false, badge: false,
      switches: [false,false,false], archives: [false,false,false], caches: [false,false,false], batteryTaken: false,
      rescued: false, abandoned: false, pendingRescue: false, encounters: 0, noise: null, outcome: null,
      explored: [[],[],[]], log: [FLOORS[0].story],
      guards: FLOORS.map(f => [{x:f.route[0][0],y:f.route[0][1],dir:'right',route:0,mode:'patrol',target:null,stun:0,search:0}]) };
    reveal(state); return state;
  }
  function addLog(state, text) { state.log.unshift(text); state.log = state.log.slice(0,5); }
  function path(state, floor, start, target) {
    const queue = [point(start.x,start.y)], visited = new Set([start.y * W + start.x]), previous = new Map();
    for (let i = 0; i < queue.length; i++) {
      const at = queue[i];
      if (at.x === target.x && at.y === target.y) {
        const result = []; let key = at.y * W + at.x;
        while (previous.has(key)) { result.unshift(point(key % W, Math.floor(key/W))); key = previous.get(key); }
        return result;
      }
      for (const [dx,dy] of Object.values(DIRECTIONS)) {
        const next = point(at.x+dx,at.y+dy), key = next.y * W + next.x;
        if (walkable(state,floor,next.x,next.y) && !visited.has(key)) { visited.add(key);previous.set(key,at.y*W+at.x);queue.push(next); }
      }
    }
    return [];
  }
  function canSee(state, guard, player = state.player) {
    const d = distance(guard,player);
    if (state.hidden && d > 1) return false;
    const [dx,dy] = DIRECTIONS[guard.dir], ox = player.x - guard.x, oy = player.y - guard.y;
    return d <= (state.flashlight ? 6 : 4) && (d <= 1 || ox*dx+oy*dy > 0 && Math.abs(ox*dy-oy*dx) <= Math.abs(ox*dx+oy*dy)) && los(state,state.floor,guard,player);
  }
  function nextGuard(state, guard) {
    if (guard.stun > 0) return point(guard.x,guard.y);
    const route = FLOORS[state.floor].route;
    let target = guard.target;
    if (guard.mode === 'patrol') {
      const at = route[guard.route];
      const idx = guard.x === at[0] && guard.y === at[1] ? (guard.route + 1) % route.length : guard.route;
      target = point(route[idx][0],route[idx][1]);
    }
    return target ? path(state,state.floor,guard,target)[0] || point(guard.x,guard.y) : point(guard.x,guard.y);
  }
  function guardsAct(state) {
    let spotted = false, contact = false;
    for (const guard of state.guards[state.floor]) {
      if (guard.stun > 0) { guard.stun--; continue; }
      if (canSee(state,guard)) { guard.mode='chase';guard.target=point(state.player.x,state.player.y);guard.search=3;spotted=true; }
      else if (state.noise && distance(guard,state.noise) <= state.noise.power && los(state,state.floor,guard,state.noise)) {
        guard.mode='investigate';guard.target=point(state.noise.x,state.noise.y);guard.search=2;
      }
      if (guard.mode === 'patrol') {
        const current = FLOORS[state.floor].route[guard.route];
        if (guard.x === current[0] && guard.y === current[1]) guard.route=(guard.route+1)%FLOORS[state.floor].route.length;
      }
      const next = nextGuard(state,guard);
      const dx = next.x-guard.x, dy=next.y-guard.y;
      if (dx || dy) guard.dir = dx > 0 ? 'right' : dx < 0 ? 'left' : dy > 0 ? 'down' : 'up';
      guard.x=next.x;guard.y=next.y;
      if (distance(guard,state.player) === 0) { contact=true;guard.stun=2; }
      if (canSee(state,guard)) { spotted=true;guard.mode='chase';guard.target=point(state.player.x,state.player.y);guard.search=3; }
      else if (guard.target && distance(guard,guard.target)===0) {
        guard.search--;
        if (guard.search <= 0) { guard.mode='patrol';guard.target=null; }
      }
    }
    if (contact) { state.resolve=Math.max(0,state.resolve-18);state.stress=Math.min(100,state.stress+20);state.encounters++;state.hidden=false;addLog(state,'巡视者擦过你的肩膀。意志 −18；他停下来低语两回合，趁现在转移。'); }
    else if (spotted) { state.resolve=Math.max(0,state.resolve-2);state.stress=Math.min(100,state.stress+10);addLog(state,'光束停在你身上。已被发现；离开视线并利用拐角。'); }
    else state.stress=Math.max(0,state.stress-6);
    if (state.noise && --state.noise.remaining <= 0) state.noise=null;
    if (state.resolve <= 0 || state.stress >= 100) {state.outcome='silenced';addLog(state,'你再也无法分辨广播和自己的心跳。下一班电梯仍在下降。');}
  }
  function interactTarget(state) {
    const candidates=[];
    for(let y=0;y<H;y++)for(let x=0;x<W;x++){
      const t=tile(state.floor,x,y), d=distance(state.player,point(x,y));
      if(d>1)continue;
      const available=t==='A'&&!state.archives[state.floor]||t==='S'&&!state.switches[state.floor]||t==='R'&&!state.rescued&&!state.abandoned||t==='X';
      if(available)candidates.push({x,y,t,d,priority:{A:0,R:1,S:2,X:3}[t]});
    }
    return candidates.sort((a,b)=>a.d-b.d||a.priority-b.priority)[0]||null;
  }
  function ending(state) {
    if(state.outcome==='silenced')return {title:'结局 · 静默协议',text:'你没能穿过封锁线。留下的脚步声，成了下一位醒来者听到的回声。'};
    if(state.outcome==='truth')return {title:'结局 · 双人证词',text:'三份记录与幸存者的证词终于拼成完整事故。广播停止了；这次，城市听见了你们。'};
    if(state.outcome==='witness')return {title:'结局 · 不完整的黎明',text:'你带走了关键证据，但仍有人、或某一页记录被留在地下。真相有了开端，也留下一个无法回答的问题。'};
    return {title:'结局 · 一个人的出口',text:'门在你背后关闭。你活着回到了街上，却无法证明地下发生过什么。收音机里，熟悉的声音再次响起。'};
  }
  function step(input, action) {
    const state=clone(input);
    if(state.outcome)return state;
    let advanced=false, switchedFloor=false;
    const fail=text=>{addLog(state,text);return state;};
    if(action==='sneak'){state.sneak=!state.sneak;addLog(state,state.sneak?'潜行开启：移动不产生噪声，但消耗体力。':'普通步行：体力不消耗，噪声半径 2 格。');return state;}
    if(state.pendingRescue && !['rescue','abandon'].includes(action))return fail('先决定是否打开隔离室。此时可暂停思考。');
    if(DIRECTIONS[action]){
      const [dx,dy]=DIRECTIONS[action], x=state.player.x+dx,y=state.player.y+dy;
      state.player.dir=action;
      if(!walkable(state,state.floor,x,y))return fail(tile(state.floor,x,y)==='D'?'安全门锁着。先在接收层找到工牌 K。':'前方是墙。碰壁不消耗回合。');
      if(state.sneak&&state.stamina===0)return fail('体力不足。空格等待恢复，或 Q 改为步行。');
      state.player.x=x;state.player.y=y;state.hidden=false;
      if(state.sneak)state.stamina--;else{state.stamina=Math.min(6,state.stamina+1);state.noise={x,y,power:2,remaining:1};}
      const t=tile(state.floor,x,y);
      if(t==='K'&&!state.badge){state.badge=true;addLog(state,'取得主控工牌。三层的安全门现在都能通过。');}
      if(t==='C'&&!state.caches[state.floor]){state.caches[state.floor]=true;state.inventory.bait+=2;state.inventory.sedative++;state.inventory.battery++;addLog(state,'找到应急箱：诱饵 +2、镇静剂 +1、电池 +1。');}
      if(t==='B'&&!state.batteryTaken){state.batteryTaken=true;state.inventory.battery++;addLog(state,'拾取一节备用电池。');}
      advanced=true;
    }else if(action==='wait'){
      state.stamina=Math.min(6,state.stamina+2);
      if(state.hidden){state.resolve=Math.min(100,state.resolve+4);state.stress=Math.max(0,state.stress-8);}
      advanced=true;
    }else if(action==='hide'){
      if(tile(state.floor,state.player.x,state.player.y)!=='H')return fail('只有标记为 H 的储物柜可以藏身。');
      state.hidden=!state.hidden;advanced=true;addLog(state,state.hidden?'你藏进储物柜。远处视线无法发现你；等待可恢复意志。贴身的巡视者仍会察觉。':'你离开储物柜。');
    }else if(action==='light'){
      if(!state.flashlight&&state.charge<=0)return fail('手电没电了。按 R 消耗一节电池。');
      state.flashlight=!state.flashlight;advanced=true;addLog(state,state.flashlight?'手电开启：视野 6 格，也更容易被看见。':'手电关闭：视野恢复 3 格。');
    }else if(action==='battery'){
      if(state.inventory.battery<=0)return fail('没有备用电池。');
      if(state.charge>=18)return fail('当前电量充足，无需浪费电池。');
      state.inventory.battery--;state.charge=18;advanced=true;addLog(state,'换上新电池，手电可再使用 18 回合。观察层的继电器也需要一节电池。');
    }else if(action==='bait'){
      if(state.inventory.bait<=0)return fail('诱饵已经用完。');
      const [dx,dy]=DIRECTIONS[state.player.dir];let target=point(state.player.x,state.player.y);
      for(let n=1;n<=4;n++){const x=state.player.x+dx*n,y=state.player.y+dy*n;if(!walkable(state,state.floor,x,y))break;target=point(x,y);}
      if(distance(target,state.player)===0)return fail('面前没有投掷空间。先面向一条走廊。');
      state.inventory.bait--;state.noise={...target,power:8,remaining:3};advanced=true;addLog(state,`诱饵在 (${target.x},${target.y}) 发声三回合；巡视者会调查声源。`);
    }else if(action==='sedative'){
      if(state.inventory.sedative<=0)return fail('镇静剂已经用完。');
      const guard=state.guards[state.floor].find(g=>distance(g,state.player)<=2&&los(state,state.floor,state.player,g));
      if(!guard)return fail('2 格视线内没有巡视者；不会消耗镇静剂。');
      guard.stun=5;guard.mode='investigate';guard.target=point(guard.x,guard.y);guard.search=1;state.inventory.sedative--;advanced=true;addLog(state,'镇静剂生效。巡视者将在接下来 4 次行动中停留原地。');
    }else if(action==='rescue'||action==='abandon'){
      if(!state.pendingRescue)return fail('附近没有等待决定的隔离室。');
      if(action==='rescue'){
        if(state.inventory.medkit<=0)return fail('缺少急救包。');
        state.inventory.medkit--;state.rescued=true;addLog(state,'你把唯一的急救包交给研究员。他沿维修通道前往出口，约定在地面作证。');
      }else{state.abandoned=true;addLog(state,'你记下隔离室的位置，独自离开。研究员没有再敲门。');}
      state.pendingRescue=false;advanced=true;
    }else if(action==='interact'){
      const target=interactTarget(state);if(!target)return fail('此处没有可互动目标；走近 A 档案、S 继电器、R 隔离室或 X 电梯。');
      if(target.t==='A'){state.archives[state.floor]=true;advanced=true;addLog(state,['档案 01：主控口令“回声 17”。发射层的继电器需要它。','档案 02：所谓巡视者，是被留在循环里的值夜人员。事故从来不是意外。','档案 03：上传凭证与原始录音已经收集。三份证据可以相互印证。'][state.floor]);}
      else if(target.t==='R'){state.pendingRescue=true;addLog(state,'隔离室：救人会消耗唯一的急救包。是否打开门，由你决定。');return state;}
      else if(target.t==='S'){
        if(state.floor===0&&!state.badge)return fail('继电器需要主控工牌 K。');
        if(state.floor===1&&state.inventory.battery<=0)return fail('观察层继电器断电，需要一节备用电池。');
        if(state.floor===2&&!state.archives[0])return fail('缺少主控口令。接收层档案 A 中记录了授权信息。');
        if(state.floor===1)state.inventory.battery--;
        state.switches[state.floor]=true;advanced=true;addLog(state,'继电器接通。本层电梯／出口解锁。');
      }else if(target.t==='X'){
        if(!state.switches[state.floor])return fail('电梯没有电，先启动本层 S 继电器。');
        if(state.floor===0&&!state.archives[0])return fail('工牌终端提示：先取走本层档案 A，里面有发射层的主控口令。');
        if(state.floor<2){state.floor++;state.player={x:1,y:1,dir:'right'};state.hidden=false;state.flashlight=false;state.noise=null;state.stamina=6;state.stress=Math.max(0,state.stress-20);state.resolve=Math.min(100,state.resolve+10);switchedFloor=true;advanced=true;addLog(state,FLOORS[state.floor].story);}
        else{const count=state.archives.filter(Boolean).length;state.outcome=count===3&&state.rescued?'truth':count>=2||state.rescued?'witness':'alone';state.turn++;addLog(state,ending(state).text);return state;}
      }
    }else return state;
    if(advanced){
      state.turn++;
      if(state.flashlight&&action!=='battery'&&--state.charge<=0){state.charge=0;state.flashlight=false;addLog(state,'手电熄灭。你仍能在近处辨认环境。');}
      if(!switchedFloor)guardsAct(state);reveal(state);
    }
    return state;
  }
  function validate(saved) {
    try {
      if(!saved||typeof saved!=='object'||Array.isArray(saved)||saved.version!==VERSION)return null;
      const integer=(v,min,max)=>Number.isInteger(v)&&v>=min&&v<=max;
      if(!integer(saved.floor,0,2)||!integer(saved.turn,0,1000000)||!integer(saved.stamina,0,6)||!integer(saved.resolve,0,100)||!integer(saved.stress,0,100)||!integer(saved.charge,0,18)||!integer(saved.encounters,0,1000000))return null;
      if(!inBounds(saved.player)||!DIRECTIONS[saved.player.dir]||!walkable(saved,saved.floor,saved.player.x,saved.player.y))return null;
      for(const name of ['flashlight','sneak','hidden','badge','rescued','abandoned','pendingRescue','batteryTaken'])if(typeof saved[name]!=='boolean')return null;
      if(saved.hidden&&tile(saved.floor,saved.player.x,saved.player.y)!=='H'||saved.rescued&&saved.abandoned||saved.flashlight&&saved.charge===0)return null;
      for(const name of ['switches','archives','caches'])if(!Array.isArray(saved[name])||saved[name].length!==3||saved[name].some(v=>typeof v!=='boolean'))return null;
      if(!saved.inventory||Object.entries({bait:7,sedative:4,battery:5,medkit:1}).some(([name,max])=>!integer(saved.inventory[name],0,max)))return null;
      if(saved.rescued&&saved.inventory.medkit!==0||saved.floor>0&&(!saved.badge||!saved.archives[0]||!saved.switches[0])||saved.floor>1&&!saved.switches[1])return null;
      if(saved.pendingRescue&&(saved.floor!==1||saved.rescued||saved.abandoned||distance(saved.player,point(1,5))>1))return null;
      if(![null,'truth','witness','alone','silenced'].includes(saved.outcome))return null;
      if(saved.outcome&&saved.outcome!=='silenced'&&(saved.floor!==2||!saved.switches[2]))return null;
      if(!Array.isArray(saved.log)||saved.log.length>5||saved.log.some(t=>typeof t!=='string'||t.length>500))return null;
      if(!Array.isArray(saved.explored)||saved.explored.length!==3||saved.explored.some(a=>!Array.isArray(a)||a.length>W*H||a.some(v=>!integer(v,0,W*H-1))))return null;
      if(!Array.isArray(saved.guards)||saved.guards.length!==3)return null;
      for(let f=0;f<3;f++){
        if(!Array.isArray(saved.guards[f])||saved.guards[f].length!==1)return null;
        for(const g of saved.guards[f])if(!inBounds(g)||!walkable(saved,f,g.x,g.y)||!DIRECTIONS[g.dir]||!integer(g.route,0,FLOORS[f].route.length-1)||!['patrol','chase','investigate'].includes(g.mode)||!integer(g.stun,0,5)||!integer(g.search,0,3)||g.target!==null&&(!inBounds(g.target)||!walkable(saved,f,g.target.x,g.target.y)))return null;
      }
      if(saved.noise!==null&&(!inBounds(saved.noise)||!integer(saved.noise.power,0,8)||!integer(saved.noise.remaining,1,3)))return null;
      const clean=clone(saved);reveal(clean);return clean;
    }catch(_){return null;}
  }
  function score(state){return Math.max(0,state.archives.filter(Boolean).length*250+(state.rescued?400:0)+(state.outcome&&state.outcome!=='silenced'?600:0)+state.resolve*5-state.turn);}
  function objectives(state){return [
    {done:state.badge,text:'取得接收层主控工牌 K'},
    {done:state.archives[0],text:'读取接收层档案 A，记下主控口令'},
    {done:state.switches[state.floor],text:state.floor===1?'为本层 S 继电器提供一节电池':'启动本层 S 继电器'},
    {done:state.archives.every(Boolean),text:`完整证据 ${state.archives.filter(Boolean).length}/3（影响结局）`},
    {done:state.rescued,text:state.abandoned?'已选择独自离开隔离室':'观察层 R：决定是否救人（影响结局）'}
  ];}
  Arcade.rules.stealth = {newState,step,validate,los,canSee,path,nextGuard,visibleCells,interactTarget,ending,score,floors:clone(FLOORS),width:W,height:H};
  Arcade.register('signalzero', api => {
    const raw=api.load?.(), restored=validate(raw);let state=restored||newState();
    const wrap=api.el('div','stealth-game');api.root.append(wrap);
    if(raw&&!restored)wrap.append(api.el('p','stealth-notice','旧进度无法读取，已安全开始新的调查。'));
    const heading=api.el('div','stealth-heading'), title=api.el('h2','','零号回声'), floorLabel=api.el('span','stealth-kicker');heading.append(title,floorLabel);wrap.append(heading);
    wrap.append(api.el('div','stealth-intro','没有倒计时。巡视者只在你行动后移动。先读地图与意图，再决定下一步。'));
    const stats=api.el('div','stealth-stats');wrap.append(stats);const statNodes={};
    for(const [key,label]of[['resolve','意志 · 归零失败'],['stress','惊恐 · 满值失败'],['stamina','体力 · 潜行消耗'],['turn','行动回合 · 每步自动保存']]){const box=api.el('div','stealth-stat'),value=api.el('strong');box.append(value,api.el('span','',label));stats.append(box);statNodes[key]=value;}
    const layout=api.el('div','stealth-layout'),left=api.el('div','stealth-map-column'),board=api.el('div','stealth-board'),side=api.el('div','stealth-sidebar');board.setAttribute('role','img');board.setAttribute('aria-label','遮蔽视野的研究所地图。右侧按钮可操作移动。');left.append(board);layout.append(left,side);wrap.append(layout);
    const cells=[];for(let y=0;y<H;y++)for(let x=0;x<W;x++){const cell=api.el('div','stealth-cell');cell.dataset.cell=`${x},${y}`;cell.setAttribute('aria-hidden','true');board.append(cell);cells.push(cell);}
    const controlPanel=api.el('div','stealth-controls stealth-control-panel');side.append(controlPanel);
    const preview=api.el('div','stealth-preview','方向键移动 · 空格等待 · Q 潜行 · E 互动。将鼠标移到操作上可预览代价。');
    const controls=api.el('div','stealth-movement');const buttons={};
    const descriptions={up:'向上',down:'向下',left:'向左',right:'向右',wait:'等待 [空格]',interact:'互动 [E]',sneak:'潜行 [Q]',hide:'藏身 [H]',light:'手电 [F]',bait:'投掷诱饵 [B]',sedative:'镇静剂 [T]',battery:'换电池 [R]'};
    function cost(action){
      if(DIRECTIONS[action]){const [dx,dy]=DIRECTIONS[action],x=state.player.x+dx,y=state.player.y+dy;return !walkable(state,state.floor,x,y)?'阻挡：不会消耗回合；面向此方向。':`${descriptions[action]}：1 回合，${state.sneak?'体力 −1，噪声 0 格':'体力 +1，噪声 2 格'}；守卫随后行动。`;}
      return {wait:'1 回合，体力 +2；藏身时意志 +4、惊恐 −8。守卫仍会行动。',interact:'互动范围为自身与相邻 1 格；读取档案／继电器消耗 1 回合。电梯抵达时守卫不会立刻行动。',sneak:'切换移动方式，不消耗回合。潜行每格消耗 1 体力；等待恢复。',hide:'只有 H 储物柜可藏身；1 回合。藏身仍会被贴身巡视者察觉。',light:'1 回合；开启后视野 6 格，守卫发现范围也扩大。每次行动消耗 1 电量。',bait:'1 回合、诱饵 −1。沿面朝方向投出最多 4 格，产生持续 3 回合、半径 8 格噪声。',sedative:'1 回合、镇静剂 −1。使 2 格视线内的巡视者额外停留 4 次行动。无目标不消耗。',battery:'1 回合、电池 −1，电量补至 18。观察层继电器也需一节电池。'}[action]||'选择下一步。';
    }
    function resultMessage(){const result=ending(state);return `${result.title}。${result.text} 复盘：${state.turn} 回合，证据 ${state.archives.filter(Boolean).length}/3，${state.rescued?'研究员获救':'未救助研究员'}，剩余意志 ${state.resolve}。`;}
    function act(action){state=step(state,action);api.save?.(state);render();if(state.outcome)api.end(resultMessage(),score(state));}
    function makeButton(action){const b=api.button(descriptions[action],()=>act(action),'stealth-button');b.dataset.action=action;b.setAttribute('aria-label',descriptions[action]);api.on(b,'mouseenter',()=>{preview.textContent=cost(action);});api.on(b,'focus',()=>{preview.textContent=cost(action);});buttons[action]=b;return b;}
    for(const action of ['interact','up','sneak','left','wait','right'])controls.append(makeButton(action));controls.append(api.el('span'),makeButton('down'),api.el('span'));controlPanel.append(controls);
    const actions=api.el('div','stealth-actions');for(const action of ['hide','light','bait','sedative','battery'])actions.append(makeButton(action));controlPanel.append(actions,preview);
    left.append(api.el('div','stealth-legend','● 你　箭头 巡视者（朝向即视线方向）　· 走廊　▧ 墙　D 工牌门　H 藏身柜　K 工牌　A 档案　S 继电器　R 隔离室　C 应急箱　B 电池　X 电梯／出口。暗格为记忆，黑格尚未探索；红格为当前可见巡视者的视线。'));
    function panel(label){const p=api.el('section','stealth-panel');p.append(api.el('h3','',label));side.append(p);return p;}
    const intentPanel=panel('观察与行动意图'),intent=api.el('div','stealth-intent');intentPanel.append(intent);
    const objectivePanel=panel('调查目标'),objectiveList=api.el('ul','stealth-objectives');objectivePanel.append(objectiveList);
    const inventoryPanel=panel('有限物资'),inventory=api.el('div','stealth-inventory');inventoryPanel.append(inventory);
    const journalPanel=panel('调查记录 · 最近五条'),journal=api.el('div','stealth-log');journal.setAttribute('aria-live','polite');journalPanel.append(journal);
    const choice=api.el('div','stealth-choice');choice.append(api.el('p','','隔离室里的人呼吸微弱。救助会用掉急救包，并改变最终证词。'));
    for(const [action,text]of[['rescue','打开门，救助研究员'],['abandon','独自离开']]){const b=api.button(text,()=>act(action),'stealth-button');b.dataset.action=action;choice.append(b);}controlPanel.append(choice);
    const recap=api.el('section','stealth-ending');recap.dataset.recap='true';wrap.append(recap);
    wrap.append(api.el('p','stealth-help','键盘：WASD / 方向键移动，Q 潜行，空格等待，E 互动，H 藏身，F 手电，B 诱饵，T 镇静剂，R 换电池。P / Esc 暂停。方向会在碰壁时改变，可借此瞄准诱饵。关闭窗口后可续玩；重开一局会清除本局进度。'));
    const symbols={'#':'▧','.':'·',P:'·',D:'D',H:'H',K:'K',A:'A',S:'S',R:'R',C:'C',B:'B',X:'X'};
    function render(){
      floorLabel.textContent=FLOORS[state.floor].name;for(const key of Object.keys(statNodes))statNodes[key].textContent=key==='stamina'?`${state[key]}/6`:key==='turn'?String(state[key]):`${state[key]}/100`;
      const visible=new Set(visibleCells(state)),known=new Set(state.explored[state.floor]),guards=state.guards[state.floor],visibleGuards=guards.filter(g=>visible.has(g.y*W+g.x));
      for(let y=0;y<H;y++)for(let x=0;x<W;x++){
        const at=y*W+x,cell=cells[at],t=tile(state.floor,x,y),seen=visible.has(at),discovered=known.has(at);
        cell.className='stealth-cell';cell.textContent=discovered?symbols[t]:'';
        if(!discovered)cell.classList.add('stealth-unknown');else if(!seen)cell.classList.add('stealth-fog');else if(t==='#')cell.classList.add('stealth-wall');else if(t!=='.'&&t!=='P')cell.classList.add('stealth-objective');
        if(seen&&t!=='#'&&visibleGuards.some(g=>g.stun===0&&canSee({...state,hidden:false},g,point(x,y))))cell.classList.add('stealth-danger');
        if(t==='K'&&state.badge||t==='A'&&state.archives[state.floor]||t==='C'&&state.caches[state.floor]||t==='B'&&state.batteryTaken||t==='R'&&(state.rescued||state.abandoned))cell.textContent=discovered?'·':'';
        if(t==='S'&&state.switches[state.floor]&&discovered)cell.textContent='✓';
        const guard=visibleGuards.find(g=>g.x===x&&g.y===y);if(guard){cell.textContent=guard.stun>0?'z':ARROWS[guard.dir];cell.classList.add('stealth-guard');}
        if(state.player.x===x&&state.player.y===y){cell.textContent=state.hidden?'◉':'●';cell.classList.add('stealth-player');if(state.hidden)cell.classList.add('stealth-hidden');}
      }
      objectiveList.replaceChildren();for(const o of objectives(state)){const li=api.el('li',o.done?'stealth-done':'',`${o.done?'✓':'○'} ${o.text}`);objectiveList.append(li);}
      intent.textContent=visibleGuards.length?visibleGuards.map(g=>{const next=nextGuard(state,g);return g.stun?`巡视者停留中：还会静止 ${g.stun} 次行动。`:`巡视者 (${g.x},${g.y}) ${ARROWS[g.dir]} · ${g.mode==='chase'?'追踪最后目击点':g.mode==='investigate'?'调查声源':'沿固定路线巡逻'}，当前意图 → (${next.x},${next.y})。视线或噪声会改变意图。`;}).join(' \n'):'视野内没有巡视者。普通视距 3 格，手电 6 格；拐角和墙会阻断视线，切勿将黑暗当成安全。';
      inventory.textContent=`诱饵 ${state.inventory.bait} · 镇静剂 ${state.inventory.sedative} · 电池 ${state.inventory.battery} · 急救包 ${state.inventory.medkit}。手电 ${state.flashlight?'开':'关'} ${state.charge}/18；工牌 ${state.badge?'已取得':'未取得'}；${state.hidden?'正在藏身':state.sneak?'潜行中':'普通步行'}。`;
      journal.replaceChildren();for(const line of state.log)journal.append(api.el('p','',line));
      buttons.sneak.classList.toggle('stealth-active',state.sneak);buttons.light.classList.toggle('stealth-active',state.flashlight);buttons.hide.classList.toggle('stealth-active',state.hidden);
      for(const button of Object.values(buttons))button.disabled=state.pendingRescue||Boolean(state.outcome);
      choice.hidden=!state.pendingRescue;recap.hidden=!state.outcome;
      if(state.outcome){const result=ending(state);recap.replaceChildren(api.el('h3','',result.title),api.el('p','',result.text),api.el('p','',`调查复盘：${state.turn} 回合 · 证据 ${state.archives.filter(Boolean).length}/3 · ${state.rescued?'研究员获救':state.abandoned?'选择独自离开':'未救助研究员'} · 遭遇 ${state.encounters} 次 · 剩余意志 ${state.resolve} · 评分 ${score(state)}。三份档案与救助共同决定结局。`));}
      api.score(score(state));api.status(`${FLOORS[state.floor].name} · 第 ${state.turn} 回合 · ${state.hidden?'藏身':state.sneak?'潜行':'步行'} · 自动保存`);
    }
    api.onKey((key,down,event)=>{if(!down||event?.repeat)return;const actions={ArrowUp:'up',w:'up',ArrowDown:'down',s:'down',ArrowLeft:'left',a:'left',ArrowRight:'right',d:'right',' ':'wait',e:'interact',q:'sneak',h:'hide',f:'light',b:'bait',t:'sedative',r:'battery'};const action=actions[key]||actions[String(key).toLowerCase()];if(action){event?.preventDefault?.();act(action);}});
    render();api.save?.(state);if(state.outcome)api.end(resultMessage(),score(state));
    return {getState:()=>({...clone(state),visible:visibleCells(state),objectives:objectives(state),guardIntents:state.guards[state.floor].map(g=>({...nextGuard(state,g),mode:g.mode}))})};
  });
})();
