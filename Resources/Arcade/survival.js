(function () {
  'use strict';
  const VERSION = 1;
  const ITEMS = {food:'口粮',water:'饮水',scrap:'零件',wire:'导线',cell:'蓄电池',meds:'药品',fuel:'燃料',cloth:'布料'};
  const LOCATIONS = [
    {id:'market',name:'街角食杂店',icon:'◈',risk:10,story:'卷帘门后还有应急储备。每次取用都留下痕迹。',loot:[{food:4,water:3},{food:2,water:2},{food:1,cloth:1}]},
    {id:'hardware',name:'五金维修铺',icon:'⚒',risk:15,story:'维修台上有导线和接头，是重建电台的第一站。',loot:[{scrap:4,wire:3},{scrap:3,wire:1},{scrap:2,cloth:1}]},
    {id:'substation',name:'废弃配电站',icon:'ϟ',risk:23,story:'一组备用电池还在。取回物资不依赖是否遇险。',loot:[{cell:1,scrap:2},{cell:1,fuel:2},{scrap:3,wire:1}]},
    {id:'clinic',name:'社区诊所',icon:'✚',risk:13,story:'药柜和消毒间仍可使用。墙上写着失散者的姓名。',loot:[{meds:3,water:2},{meds:2,cloth:2},{water:2,cloth:1}]},
    {id:'apartments',name:'旧公寓楼',icon:'▥',risk:18,story:'有人在空楼里留了灯。物资和幸存者都可能在这里。',loot:[{food:2,fuel:2,cloth:2},{food:2,water:2},{scrap:2,cloth:2}]},
    {id:'tower',name:'河畔通信塔',icon:'⌁',risk:25,story:'可用作电台的备用路线；高处的风带来奇怪的人声。',loot:[{wire:3,cell:1},{scrap:3,wire:2},{water:2,fuel:1}]}
  ];
  const PROJECTS = [
    {id:'power',name:'接通备用供电',cost:{scrap:2,cell:1},detail:'电台修复第 1 步：消耗蓄电池，建立独立电源。'},
    {id:'antenna',name:'架设屋顶天线',cost:{scrap:2,wire:2},detail:'电台修复第 2 步：架好天线，才可能联系城外。'},
    {id:'radio',name:'校准救援电台',cost:{scrap:2,wire:1},detail:'需先完成供电与天线；修好后，每天可以呼叫一次。'},
    {id:'barricade',name:'加固门窗',cost:{scrap:3},detail:'最多 2 级。每级降低夜间侵扰概率 14 个百分点。'},
    {id:'cot',name:'制作隔潮卧铺',cost:{scrap:3},detail:'每夜额外恢复 6 点理智；睡眠也能缓慢缓解伤势。'},
    {id:'filter',name:'修建雨水过滤器',cost:{scrap:2,wire:1},detail:'此后可用 1 行动收集 2 份饮水，缓解长期缺水。'},
    {id:'bandage',name:'制作应急敷料',cost:{cloth:1,water:1},detail:'布料与洁净水制作 1 份药品；可重复制作。'}
  ];
  function option(id,title,detail,cost,effect){return {id,title,detail,cost:cost||{},effect};}
  const EVENTS = [
    {id:'child',title:'门外的退烧药',text:'隔着门板，一个女人描述孩子的体温。她不肯说住在哪栋楼，也许是在保护自己。你的药柜并不充裕。',choices:[
      option('help','分出一份药','药品 −1；邻里信任 +2，帮助 1 人，理智 +7。',{meds:1},s=>{s.trust+=2;s.savedPeople++;s.sanity+=7;}),
      option('refuse','请她去下一条街','不消耗物资；理智 −6，邻里信任 −1。',{},s=>{s.sanity-=6;s.trust--;})]},
    {id:'technician',title:'没有证件的维修工',text:'陌生人准确地叫出了配电站的型号。他愿意留下城区危险路段的标记，换一顿饭和一瓶水。',choices:[
      option('host','交换食物与路线','口粮 −1、饮水 −1；今后探索遇险率降低 8 个百分点，信任 +2。',{food:1,water:1},s=>{s.flags.guide=true;s.trust+=2;}),
      option('barter','只交换工具','饮水 −1；零件 +2，信任 +1。',{water:1},s=>{s.inventory.scrap+=2;s.trust++;}),
      option('refuse','不让他靠近','不消耗物资；理智 −3。',{},s=>{s.sanity-=3;})]},
    {id:'voice',title:'与你相同的声音',text:'断电的录音机传来你的声音，报出了明天的日期。也可能只是电磁串音。你必须决定如何处理它。',choices:[
      option('verify','接线记录频谱','导线 −1；理智 −3，获得救援识别码。电台修复后，每次发报噪声仅 +1（原为 +3）。',{wire:1},s=>{s.sanity-=3;s.flags.code=true;}),
      option('unplug','拔掉插头，记下时间','不消耗物资；噪声 −2，理智 −2。',{},s=>{s.noise-=2;s.sanity-=2;})]},
    {id:'warehouse',title:'锁住的储藏室',text:'储藏室贴着“给还没回来的人”。锁已经松动。货架上的口粮足够帮你多撑一晚，但物资的主人可能还活着。',choices:[
      option('force','撬开门带走储备','口粮 +3、饮水 +2；噪声 +3，理智 −6，愧疚 +1。',{},s=>{s.inventory.food+=3;s.inventory.water+=2;s.noise+=3;s.sanity-=6;s.guilt++;}),
      option('leave','留下纸条，保持原样','不获得物资；信任 +1，理智 +2。',{},s=>{s.trust++;s.sanity+=2;})]},
    {id:'darkroom',title:'没有脚步的房间',text:'楼道尽头传来一声敲击，隔了很久又是一声。房间里有一个落在塌陷地板边的急救包。',choices:[
      option('rope','用布条把自己系住','布料 −1；药品 +1、饮水 +2，理智 −2。',{cloth:1},s=>{s.inventory.meds++;s.inventory.water+=2;s.sanity-=2;}),
      option('reach','直接跨过裂缝','药品 +1、布料 +2；生命 −8、伤势 +1、理智 −4。',{},s=>{s.inventory.meds++;s.inventory.cloth+=2;s.hp-=8;s.injury++;s.sanity-=4;}),
      option('leave','关门撤离','不消耗物资；理智 −2。',{},s=>{s.sanity-=2;})]},
    {id:'flood',title:'地下室涨水',text:'污水顺着楼梯涌来，水里漂着两箱未拆封的饮水。阀门锈死，继续搬运会被浸泡的电线划伤。',choices:[
      option('valve','换掉阀门接头','零件 −1；饮水 +2、噪声 −1。',{scrap:1},s=>{s.inventory.water+=2;s.noise--;}),
      option('carry','涉水搬回密封箱','饮水 +3；生命 −7、伤势 +1。',{},s=>{s.inventory.water+=3;s.hp-=7;s.injury++;}),
      option('seal','封闭地下室','不获得物资；噪声 −1，理智 −2。',{},s=>{s.noise--;s.sanity-=2;})]},
    {id:'guard',title:'守门人的请求',text:'受伤的守门人还在等同伴。他说自己知道哪条巷子不用经过巡逻灯，但希望先给伤口止血。',choices:[
      option('treat','帮他处理伤口','药品 −1；帮助 1 人、信任 +2；夜间概率额外降低 4 个百分点。',{meds:1},s=>{s.savedPeople++;s.trust+=2;s.flags.watch=true;}),
      option('water','留下一瓶水','饮水 −1；信任 +1，理智 +2。',{water:1},s=>{s.trust++;s.sanity+=2;}),
      option('leave','你也救不了所有人','不消耗物资；愧疚 +1、理智 −6。',{},s=>{s.guilt++;s.sanity-=6;})]},
    {id:'rations',title:'消失的口粮',text:'门边有小脚印，口粮箱的扎带被拆开了。一个瘦小的身影还在墙后等着。把门锁上也许就能结束这一切。',choices:[
      option('share','包好两份口粮放在门口','口粮 −2；帮助 1 人、信任 +2、理智 +5。',{food:2},s=>{s.savedPeople++;s.trust+=2;s.sanity+=5;}),
      option('secure','修好箱锁，留下一张纸条','零件 −1；保住储备，理智 −2。',{scrap:1},s=>{s.sanity-=2;}),
      option('chase','追到街角追回口粮','口粮 +1；噪声 +2、理智 −5、信任 −1。',{},s=>{s.inventory.food++;s.noise+=2;s.sanity-=5;s.trust--;})]},
    {id:'names',title:'被划掉的名单',text:'旧笔记本里记录了等待转移的住户。最后一页是熟悉的救援识别码。每一行姓名旁边都留着尚未填写的空格。',choices:[
      option('copy','抄下名单与频率','理智 −5；获得救援识别码，电台修复后每次发报噪声仅 +1。',{},s=>{s.sanity-=5;s.flags.code=true;}),
      option('return','带着补给去核对住户','口粮 −1；帮助 1 人、信任 +2、理智 +3。',{food:1},s=>{s.savedPeople++;s.trust+=2;s.sanity+=3;}),
      option('burn','烧掉湿透的纸页取暖','燃料 +1；愧疚 +1、理智 −5。',{},s=>{s.inventory.fuel++;s.guilt++;s.sanity-=5;})]},
    {id:'cough',title:'隔墙的咳嗽',text:'你的喉咙开始刺痛。有人隔着墙问：你是不是也听到了楼上的脚步？疲劳与感染现在看起来很像。',choices:[
      option('medicine','服药并消毒水杯','药品 −1；生命 +8、伤势 −1、理智 +3。',{meds:1},s=>{s.hp+=8;s.injury--;s.sanity+=3;}),
      option('isolate','用干净布料做临时防护','布料 −1；理智 −2，避免身体损耗。',{cloth:1},s=>{s.sanity-=2;}),
      option('ignore','把症状归因于疲劳','不消耗物资；生命 −10、理智 −3。',{},s=>{s.hp-=10;s.sanity-=3;})]},
    {id:'beacon',title:'第二个救援频率',text:'另一个频道承诺今晚就来接人，却从不回答你的校验词。信号来自城里。你不知道是幸存者的误报，还是有人在等你走出门。',choices:[
      option('analyze','比较两段播报的间隔','理智 −4；获得识别码，电台修复后每次发报噪声仅 +1。',{},s=>{s.sanity-=4;s.flags.code=true;}),
      option('warn','向邻里广播警告','噪声 +3；信任 +2，帮助 1 人。',{},s=>{s.noise+=3;s.trust+=2;s.savedPeople++;}),
      option('silence','关闭接收器','噪声 −2；理智 −3。',{},s=>{s.noise-=2;s.sanity-=3;})]},
    {id:'family',title:'没有回应的窗户',text:'三楼窗边悬着求助的白布。昨夜那里有人挥手，今天只剩一只空水壶。你可以留下物资，也可以给救援队标记位置。',choices:[
      option('supply','把饮水吊上去','饮水 −2；帮助 2 人，信任 +2、理智 +4。',{water:2},s=>{s.savedPeople+=2;s.trust+=2;s.sanity+=4;}),
      option('mark','敲击管道，标记窗口','噪声 +2；帮助 1 人，理智 −2。',{},s=>{s.noise+=2;s.savedPeople++;s.sanity-=2;}),
      option('leave','绕过这栋楼','不消耗物资；愧疚 +1，理智 −8。',{},s=>{s.guilt++;s.sanity-=8;})]},
    {id:'generator',title:'还在运转的发电机',text:'有人推来一台冒烟的发电机，愿意换你手上的燃料。他说天亮后就离开，却不断看向你屋顶的天线。',choices:[
      option('trade','给他一罐燃料换电池','燃料 −1；蓄电池 +1、零件 +2，信任 +1。',{fuel:1},s=>{s.inventory.cell++;s.inventory.scrap+=2;s.trust++;}),
      option('repair','帮他接好油管','零件 −1；燃料 +2、噪声 +2、生命 −4。',{scrap:1},s=>{s.inventory.fuel+=2;s.noise+=2;s.hp-=4;}),
      option('refuse','结束交易，遮住窗户','不消耗物资；噪声 −1、理智 +2。',{},s=>{s.noise--;s.sanity+=2;})]},
    {id:'boat',title:'医疗频道的留言',text:'医疗频道反复播放一份缺药清单，最后是一个河岸坐标。发信人不求你承诺，只希望仍有人愿意听完。',choices:[
      option('donate','留下密封药包与位置','药品 −1；帮助 1 人、信任 +2、理智 +5。',{meds:1},s=>{s.savedPeople++;s.trust+=2;s.sanity+=5;}),
      option('exchange','交换河岸的燃料储备','口粮 −2；燃料 +2、信任 +1。',{food:2},s=>{s.inventory.fuel+=2;s.trust++;}),
      option('listen','听到留言结束再关机','噪声 −1；理智 −3。',{},s=>{s.noise--;s.sanity-=3;})]}
  ];
  const OUTCOMES = {
    community:{title:'黎明的名单',text:'救援车按照你的信标抵达。门外的人不再只是模糊的脚步声：有人叫出了你的名字，也有人把你帮助过的人带到集合点。你没能解释长夜里的一切，但这次没有人被刻意留在黑暗里。'},
    survivor:{title:'一个人的频率',text:'接应者终于报对了校验词。你活着走出了这座城，电台里保存着所有求救与沉默。生存不是清白的证明；名单上剩下的空格，将由你自己记住。'},
    refuge:{title:'仍未熄灭的灯',text:'第七夜过去，救援队仍没找到你的屋顶。你依靠加固的房间和剩下的补给活了下来。远处天际终于亮起微光，但这只是守住避难所的结局，尚未完成撤离。'},
    lost:{title:'无人应答',text:'第七夜的最后一段广播结束了。信标没能指向你的房间，避难所也无法支持更久的等待。你留下的日志会告诉后来者：这场长夜里，你曾认真尝试过。'},
    death:{title:'最后一页',text:'身体先于电台停了下来。遗留的日志记下了每次取舍，暴露、伤势与缺乏补给终于叠在了同一个夜晚。'},
    collapse:{title:'频率之外',text:'你已经无法分清电台里的人声和墙后的回响。门从里面锁上了，最后一条记录只剩重复的日期。'}
  };
  const clamp=(n,min,max)=>Math.max(min,Math.min(max,n));
  const clone=value=>JSON.parse(JSON.stringify(value));
  const eventFor=id=>EVENTS.find(e=>e.id===id);
  const costText=cost=>Object.entries(cost).map(([id,n])=>ITEMS[id]+' ×'+n).join('、')||'无物资消耗';
  const canPay=(s,cost)=>Object.entries(cost).every(([id,n])=>s.inventory[id]>=n);
  function pay(s,cost){for(const [id,n] of Object.entries(cost))s.inventory[id]-=n;}
  function random(s){s.rng=(Math.imul(s.rng,1664525)+1013904223)>>>0;return s.rng/4294967296;}
  function log(s,text){s.log.unshift('第 '+s.day+' 天 · '+text);s.log=s.log.slice(0,80);}
  function normalize(s){
    for(const key of ['hp','sanity','hunger','thirst'])s[key]=clamp(s[key],0,100);
    s.injury=clamp(s.injury,0,5);s.noise=clamp(s.noise,0,10);s.trust=clamp(s.trust,-10,20);s.signal=clamp(s.signal,0,3);
    for(const key of Object.keys(ITEMS))s.inventory[key]=clamp(s.inventory[key],0,99);
  }
  function initial(seed,difficulty){
    const s={version:VERSION,screen:'playing',difficulty,rng:seed>>>0,day:1,ap:4,hp:100,sanity:82,hunger:0,thirst:0,injury:0,noise:0,trust:0,guilt:0,savedPeople:0,signal:0,lastSignalDay:0,inventory:{food:difficulty==='hard'?5:7,water:difficulty==='hard'?5:7,scrap:3,wire:0,cell:0,meds:2,fuel:2,cloth:3},upgrades:{power:false,antenna:false,radio:false,barricade:0,cot:false,filter:false},flags:{guide:false,watch:false,code:false,codeUsed:false},visits:Object.fromEntries(LOCATIONS.map(l=>[l.id,0])),deck:EVENTS.map(e=>e.id),eventIndex:0,pending:null,history:[],log:[],outcome:null,tab:'map',nights:0,attacks:0};
    for(let i=s.deck.length-1;i>0;i--){const j=Math.floor(random(s)*(i+1));[s.deck[i],s.deck[j]]=[s.deck[j],s.deck[i]];}
    log(s,'全城断电。救援通知：第 7 夜接应，需修好电台并在至少 3 个不同日期呼叫。');
    queueEvent(s,'黎明来访');return s;
  }
  function queueEvent(s,source){if(!s.pending&&s.eventIndex<s.deck.length){s.pending={id:s.deck[s.eventIndex++],source};}}
  function exploreRisk(s,location){return clamp(location.risk+(s.difficulty==='hard'?9:0)+s.injury*4+(s.ap===1?8:0)+(s.hunger>=60?8:0)+(s.thirst>=60?8:0)-(s.flags.guide?8:0),3,85);}
  function nightRisk(s){return clamp(10+s.noise*8+s.day*2+(s.difficulty==='hard'?9:0)-s.upgrades.barricade*14-Math.max(0,s.trust)*2-(s.flags.watch?4:0),3,88);}
  function projectAllowed(s,p){
    if(s.screen!=='playing'||s.pending||s.ap<1||!canPay(s,p.cost))return false;
    if(p.id==='radio')return s.upgrades.power&&s.upgrades.antenna&&!s.upgrades.radio;
    if(p.id==='barricade')return s.upgrades.barricade<2;
    if(p.id==='bandage')return true;
    return !s.upgrades[p.id];
  }
  function useCode(s){if(s.upgrades.radio&&s.flags.code&&!s.flags.codeUsed){s.flags.codeUsed=true;log(s,'识别码校验成功：之后发报噪声仅 +1（原为 +3），仍需在 3 个不同日期主动呼叫。');}}
  function objective(s){
    if(!s.upgrades.power)return '先去五金维修铺与配电站取回材料，再接通备用供电。';
    if(!s.upgrades.antenna)return '架设屋顶天线：需要 2 零件、2 导线、1 行动。';
    if(!s.upgrades.radio)return '校准救援电台：需要 2 零件、1 导线、1 行动。';
    if(s.signal<3)return '每天呼叫一次救援；定位进度 '+s.signal+' / 3。注意广播会增加噪声。';
    return '定位已完成。维持补给与理智，活到第 7 夜；剩余行动可帮助邻里或加固避难所。';
  }
  function finish(s,outcome){s.outcome=outcome;s.screen='ended';s.pending=null;log(s,'结局：'+OUTCOMES[outcome].title+'。');}
  function checkFailure(s){if(s.hp<=0)finish(s,'death');else if(s.sanity<=0)finish(s,'collapse');}
  function act(s,action,value){
    if(s.screen!=='playing')return false;
    if(action==='choice'){
      if(!s.pending)return false;const event=eventFor(s.pending.id),choice=event.choices.find(c=>c.id===value);
      if(!choice||!canPay(s,choice.cost))return false;pay(s,choice.cost);choice.effect(s);
      s.history.push({id:event.id,choice:choice.id,day:s.day});log(s,'【'+event.title+'】'+choice.title+'；'+choice.detail);s.pending=null;useCode(s);normalize(s);checkFailure(s);return true;
    }
    if(s.pending)return false;
    if(action==='night'){resolveNight(s);return true;}
    if(s.ap<1)return false;
    if(action==='explore'){
      const location=LOCATIONS.find(l=>l.id===value);if(!location||s.visits[value]>=location.loot.length)return false;
      const risk=exploreRisk(s,location),first=s.visits[value]===0,loot=location.loot[s.visits[value]++];
      for(const [id,n] of Object.entries(loot))s.inventory[id]+=n;
      s.ap--;s.noise++;s.hunger+=3;s.thirst+=4;
      if(random(s)*100<risk){s.hp-=s.difficulty==='hard'?12:8;s.sanity-=5;s.injury++;log(s,location.name+'：带回 '+costText(loot)+'。遭遇意外（原遇险率 '+risk+'%），生命 −'+(s.difficulty==='hard'?12:8)+'、伤势 +1、理智 −5。');}
      else log(s,location.name+'：带回 '+costText(loot)+'。安全返回（遇险率 '+risk+'%）。');
      normalize(s);checkFailure(s);if(first&&s.screen==='playing')queueEvent(s,'探索后遇见');return true;
    }
    if(action==='project'){
      const p=PROJECTS.find(p=>p.id===value);if(!p||!projectAllowed(s,p))return false;pay(s,p.cost);s.ap--;
      if(p.id==='barricade')s.upgrades.barricade++;else if(p.id==='bandage')s.inventory.meds++;else s.upgrades[p.id]=true;
      log(s,p.name+'完成：消耗 '+costText(p.cost)+'，行动 −1。');useCode(s);normalize(s);return true;
    }
    if(action==='transmit'){
      if(!s.upgrades.radio||s.lastSignalDay===s.day||s.signal>=3)return false;
      s.ap--;s.lastSignalDay=s.day;s.signal++;const noise=s.flags.codeUsed?1:3;s.noise+=noise;normalize(s);log(s,'呼叫救援：定位 '+s.signal+' / 3，噪声 +'+noise+'、行动 −1。');return true;
    }
    if(action==='rest'){s.ap--;s.hp+=8;s.sanity+=12;s.hunger+=2;s.noise--;log(s,'闭目休整：生命 +8、理智 +12、噪声 −1、饥饿 +2、行动 −1。');}
    else if(action==='heal'){if(s.inventory.meds<1)return false;s.inventory.meds--;s.ap--;s.hp+=22;s.sanity+=3;s.injury-=2;log(s,'处理伤口：药品 −1、生命 +22、伤势 −2、理智 +3、行动 −1。');}
    else if(action==='water'){if(!s.upgrades.filter)return false;s.ap--;s.inventory.water+=2;log(s,'过滤雨水：饮水 +2、行动 −1。');}
    else if(action==='meal'){if(!canPay(s,{food:1,fuel:1}))return false;pay(s,{food:1,fuel:1});s.ap--;s.hunger-=30;s.hp+=7;s.sanity+=6;log(s,'煮一顿热饭：口粮 −1、燃料 −1、饥饿 −30、生命 +7、理智 +6、行动 −1。不替代夜间口粮。');}
    else if(action==='salvage'){s.ap--;s.inventory.scrap++;s.noise++;s.sanity-=2;log(s,'拆解废弃家具：零件 +1、噪声 +1、理智 −2、行动 −1。');}
    else return false;
    normalize(s);checkFailure(s);return true;
  }
  function resolveNight(s){
    const before={food:s.inventory.food,water:s.inventory.water},risk=nightRisk(s);
    if(before.food>0){s.inventory.food--;s.hunger-=18;}else s.hunger+=28;
    if(before.water>0){s.inventory.water--;s.thirst-=24;}else s.thirst+=38;
    normalize(s);let damage=Math.max(0,Math.floor((s.hunger-45)/5))+Math.max(0,Math.floor((s.thirst-40)/4))+s.injury*2;
    if(s.difficulty==='hard')damage+=2;
    s.hp-=damage;s.sanity+=s.upgrades.cot?8:2;
    if(s.hunger>=60||s.thirst>=60)s.sanity-=8;
    log(s,'夜间补给：'+(before.food?'口粮 −1，饥饿 −18':'无口粮，饥饿 +28')+'；'+(before.water?'饮水 −1，口渴 −24':'无饮水，口渴 +38')+'。伤势与匮乏造成生命 −'+damage+'。');
    if(random(s)*100<risk){const hurt=8+Math.max(0,s.noise-3)*2+(s.difficulty==='hard'?3:0);s.hp-=hurt;s.sanity-=8;if(!s.upgrades.barricade)s.injury++;s.attacks++;log(s,'夜间有人试探门窗（侵扰率 '+risk+'%）：生命 −'+hurt+'、理智 −8'+(!s.upgrades.barricade?'、伤势 +1':'；加固阻止了新增伤势')+'。');}
    else log(s,'门外的声音在天亮前散去（侵扰率 '+risk+'%）。');
    if(s.inventory.fuel>0&&s.sanity<70){s.inventory.fuel--;s.sanity+=5;log(s,'燃料 −1：点起遮光炉，理智 +5。');}
    if(s.upgrades.cot&&s.injury>0){s.injury--;log(s,'隔潮卧铺帮助恢复：伤势 −1。');}
    s.noise-=3;s.nights++;normalize(s);checkFailure(s);if(s.screen==='ended')return;
    if(s.day===7){
      if(s.upgrades.radio&&s.signal>=3)finish(s,s.savedPeople>=3&&s.trust>=4&&s.guilt<=1?'community':'survivor');
      else finish(s,s.upgrades.barricade>=1&&s.hp>=35&&s.sanity>=25&&s.inventory.food>=1&&s.inventory.water>=1?'refuge':'lost');
      return;
    }
    s.day++;s.ap=4;log(s,'天亮了。获得 4 次行动。'+objective(s));queueEvent(s,'黎明来访');
  }
  function validSave(s){
    if(!s||typeof s!=='object'||s.version!==VERSION||!['playing','ended'].includes(s.screen)||!['normal','hard'].includes(s.difficulty))return false;
    const ranges={rng:[0,4294967295],day:[1,7],ap:[0,4],hp:[0,100],sanity:[0,100],hunger:[0,100],thirst:[0,100],injury:[0,5],noise:[0,10],trust:[-10,20],guilt:[0,20],savedPeople:[0,30],signal:[0,3],lastSignalDay:[0,7],eventIndex:[0,EVENTS.length],nights:[0,7],attacks:[0,7]};
    for(const [key,[min,max]] of Object.entries(ranges))if(!Number.isInteger(s[key])||s[key]<min||s[key]>max)return false;
    if(!s.inventory||Object.keys(ITEMS).some(k=>!Number.isInteger(s.inventory[k])||s.inventory[k]<0||s.inventory[k]>99))return false;
    if(!s.upgrades||!Number.isInteger(s.upgrades.barricade)||s.upgrades.barricade<0||s.upgrades.barricade>2||['power','antenna','radio','cot','filter'].some(k=>typeof s.upgrades[k]!=='boolean'))return false;
    if(s.upgrades.radio&&(!s.upgrades.power||!s.upgrades.antenna))return false;
    if(!s.flags||['guide','watch','code','codeUsed'].some(k=>typeof s.flags[k]!=='boolean')||(s.flags.codeUsed&&(!s.flags.code||!s.upgrades.radio)))return false;
    if(!s.visits||LOCATIONS.some(l=>!Number.isInteger(s.visits[l.id])||s.visits[l.id]<0||s.visits[l.id]>l.loot.length))return false;
    if(!Array.isArray(s.deck)||s.deck.length!==EVENTS.length||new Set(s.deck).size!==EVENTS.length||s.deck.some(id=>!eventFor(id)))return false;
    if(s.pending!==null&&(!s.pending||!eventFor(s.pending.id)||typeof s.pending.source!=='string'||s.pending.source.length>40||s.deck[s.eventIndex-1]!==s.pending.id))return false;
    if(!Array.isArray(s.history)||s.history.length>EVENTS.length||s.history.some(h=>!h||!eventFor(h.id)?.choices.some(c=>c.id===h.choice)||!Number.isInteger(h.day)||h.day<1||h.day>s.day)||new Set(s.history.map(h=>h.id)).size!==s.history.length)return false;
    if(s.eventIndex!==s.history.length+(s.pending?1:0)&&s.screen!=='ended')return false;
    if(!Array.isArray(s.log)||s.log.length>80||s.log.some(t=>typeof t!=='string'||t.length>1000)||!['map','shelter','log'].includes(s.tab))return false;
    if(s.lastSignalDay>s.day||s.nights>s.day||(s.screen==='playing'&&(s.hp===0||s.sanity===0||s.outcome!==null||s.nights!==s.day-1)))return false;
    if(s.screen==='ended'&&(!Object.hasOwn(OUTCOMES,s.outcome)||s.pending!==null))return false;
    return true;
  }
  Arcade.rules.survival={initial,act,exploreRisk,nightRisk,validSave,objective,locations:LOCATIONS.map(l=>({id:l.id,name:l.name,risk:l.risk,loot:clone(l.loot)})),events:EVENTS.map(e=>({id:e.id,title:e.title,choices:e.choices.map(c=>({id:c.id,cost:clone(c.cost),detail:c.detail}))}))};
  Arcade.register('blackout',api=>{
    let state=null,notice='';
    try{const stored=api.load?.();if(stored){if(validSave(stored))state=clone(stored);else{notice='旧进度不完整或已损坏，已安全回到新旅程。';api.clearSave?.();}}}catch(_){notice='暂时无法读取旧进度，你仍可开始新的旅程。';}
    const app=api.el('div','survival-app');api.root.append(app);
    function button(title,action,value,disabled=false,extra=''){
      const b=api.button(title,()=>{
        if(action==='start'){state=initial(api.int(0,4294967295),value);saveAndRender();return;}
        if(action==='tab'){if(state){state.tab=value;saveAndRender();}return;}
        if(state&&act(state,action,value))saveAndRender();
      },'survival-button '+extra);
      b.dataset.action=action+(value?'-'+value:'');b.disabled=disabled;return b;
    }
    function saveAndRender(){
      if(state){try{api.save?.(state);}catch(_){notice='当前进度暂未写入磁盘，请保留本局窗口。';}}render();
      if(state?.screen==='ended')api.end(endMessage(),score());
    }
    function endMessage(){return OUTCOMES[state.outcome].title+' · '+(['community','survivor'].includes(state.outcome)?'救援成功':state.outcome==='refuge'?'活下来，但尚未撤离':'撤离失败')+' · '+state.nights+' 夜 / 帮助 '+state.savedPeople+' 人。关闭提示后可查看完整结局和日志。';}
    function score(){return state?state.nights*100+state.signal*100+state.savedPeople*40+state.hp+state.sanity+(state.outcome==='community'?500:0):0;}
    function text(tag,cls,value){return api.el(tag,cls,value);}
    function panel(title){const p=text('section','survival-panel','');if(title)p.append(text('h3','',title));return p;}
    function render(){
      app.replaceChildren();if(notice)app.append(text('div','survival-notice',notice));
      if(!state){renderStart();api.status('七日生存 · 选择难度开始');return;}
      api.score(score());api.status(state.screen==='ended'?OUTCOMES[state.outcome].title:'第 '+state.day+' 天 · '+state.ap+' 行动 · 定位 '+state.signal+'/3');
      renderHero();if(state.screen==='ended'){renderEnding();return;}
      renderStats();const columns=text('div','survival-columns',''),main=text('div','survival-main',''),side=text('aside','survival-sidebar','');columns.append(main,side);app.append(columns);
      if(state.pending)main.append(renderEvent());
      const tabs=text('nav','survival-tabs','');tabs.setAttribute('aria-label','避难所功能');
      for(const [id,title] of [['map','探索地图'],['shelter','避难所制作'],['log','事件日志']])tabs.append(button(title,'tab',id,false,state.tab===id?'survival-button-active':''));main.append(tabs);
      if(state.tab==='map')renderMap(main);else if(state.tab==='shelter')renderShelter(main);else renderLog(main,80);
      const goal=panel('撤离计划');goal.append(text('div','survival-objective',objective(state)));
      const list=text('ul','survival-objective-list','');
      for(const [done,label] of [[state.upgrades.power,'备用供电'],[state.upgrades.antenna,'屋顶天线'],[state.upgrades.radio,'电台校准'],[state.signal>=3,'定位信号 '+state.signal+' / 3'],[state.nights===7,'活到第 7 夜']])list.append(text('li',done?'survival-complete':'',(done?'✓ ':'○ ')+label));goal.append(list);side.append(goal);
      const inventory=panel('储备物资'),grid=text('div','survival-inventory','');for(const [id,name] of Object.entries(ITEMS)){const item=text('div','survival-item','');item.append(text('span','',name),text('strong','',state.inventory[id]));grid.append(item);}inventory.append(grid);side.append(inventory);
      const actions=panel('维持生存'),group=text('div','survival-projects',''),blocked=!!state.pending||state.ap<1;
      const daily=[['rest','闭目休整','1 行动 · 生命 +8 / 理智 +12 / 噪声 −1 / 饥饿 +2',false],['heal','处理伤口','1 行动 + 1 药品 · 生命 +22 / 伤势 −2',state.inventory.meds<1],['meal','煮一顿热饭','1 行动 + 1 口粮 + 1 燃料 · 饥饿 −30 / 生命 +7 / 理智 +6',!canPay(state,{food:1,fuel:1})],['water','收集过滤水','1 行动 · 饮水 +2；需先修建过滤器',!state.upgrades.filter],['salvage','拆解废弃家具','1 行动 · 零件 +1 / 噪声 +1 / 理智 −2',false]];
      if(state.upgrades.radio)daily.unshift(['transmit','呼叫救援',state.signal>=3?'定位已完成，不必继续发报':state.lastSignalDay===state.day?'今日已呼叫，明日可再次发送':'1 行动 · 定位 +1 / 噪声 +'+(state.flags.codeUsed?1:3)+'；每天限 1 次',state.signal>=3||state.lastSignalDay===state.day]);
      for(const [id,title,detail,locked] of daily){const b=button('',id,null,blocked||locked,'survival-project');b.append(text('strong','',title),text('small','',detail));group.append(b);}actions.append(group);side.append(actions);
      const night=text('div','survival-night',''),nightDamage=Math.max(0,Math.floor(((state.inventory.food?Math.max(0,state.hunger-18):Math.min(100,state.hunger+28))-45)/5))+Math.max(0,Math.floor(((state.inventory.water?Math.max(0,state.thirst-24):Math.min(100,state.thirst+38))-40)/4))+state.injury*2+(state.difficulty==='hard'?2:0);
      night.append(text('div','survival-night-preview','今夜：'+(state.inventory.food?'消耗 1 口粮':'缺少口粮，饥饿 +28')+'；'+(state.inventory.water?'消耗 1 饮水':'缺少饮水，口渴 +38')+'。基础生命损耗 '+nightDamage+'；侵扰率 '+nightRisk(state)+'%（噪声越高越危险）。'),button(state.day===7?'守住最后一夜':'结束第 '+state.day+' 天 · 入夜','night',null,!!state.pending,'survival-button-primary'));
      if(state.ap>0)night.append(text('p','survival-footnote','还有 '+state.ap+' 次行动，直接入夜会放弃。人物事件需先作出选择。'));side.append(night);
      if(state.tab!=='log')renderLog(side,5);
    }
    function renderStart(){
      const start=text('div','survival-start','');start.append(text('div','survival-kicker','BLACKOUT / A SEVEN-DAY SURVIVAL STORY'),text('h2','','长夜避难所'),text('p','','电网瘫痪后的第一个晚上，你在屋顶收到通知：七天后，救援队只会接走完成信标定位的人。街区没有安静下来。你能信任谁，又愿意为谁保留一份物资？'));
      const grid=text('div','survival-start-grid','');for(const [id,title,desc] of [['normal','普通 · 留有余地','7 份口粮与饮水，风险较低。物资确定掉落，遇险只损耗身体；适合首次体验。'],['hard','艰难 · 余地有限','5 份口粮与饮水，探索与夜间风险更高，每夜额外失去生命。需要主动治疗和储备。']]){const b=button('','start',id,false,'survival-difficulty');b.append(text('strong','',title),text('span','',desc),text('em','','开始七日旅程 →'));grid.append(b);}start.append(grid,text('p','','玩法：每日 4 行动 → 探索与制作 → 人物事件抉择 → 结算补给与夜间风险。先取回导线和电池，修复电台，在 3 个不同日期呼叫完成定位。所有选择即时保存，随时离开后继续。'),text('p','survival-warning','主题提示：生存压力、心理惊悚、陌生人的道德困境。没有血腥画面或突然惊吓。游戏是原创虚构故事。'),text('p','survival-footnote','全程离线 · 概率公开 · 本机自动存档 · P / Esc 暂停'));app.append(start);
    }
    function renderHero(){
      const hero=text('header','survival-hero',''),title=text('div','','');title.append(text('div','survival-kicker','BLACKOUT / SHELTER 07'),text('h2','survival-title','长夜避难所'),text('p','survival-subtitle',state.screen==='ended'?'七日记录已归档 · 可在下方回看每一次选择':'全城停电 · '+(state.difficulty==='hard'?'艰难':'普通')+'难度 · '+(state.pending?'有人需要你的回应':'在天黑前做出取舍')));const day=text('div','survival-day','第 '+state.day+' / 7 天');day.append(text('small','',state.screen==='ended'?'旅程结束':'剩余 '+state.ap+' 次行动'));const bars=text('div','survival-radio','');for(let i=0;i<3;i++){const bar=text('span',i<state.signal?'survival-radio-lit':'','');bar.style.height=(10+i*7)+'px';bars.append(bar);}day.append(bars);hero.append(title,day);app.append(hero);
    }
    function renderStats(){
      const stats=text('div','survival-stats','');for(const [key,title,value,warning] of [['hp','生命',state.hp,state.hp<=35],['sanity','理智',state.sanity,state.sanity<=30],['hunger','饥饿',state.hunger,state.hunger>=60],['thirst','口渴',state.thirst,state.thirst>=60],['injury','伤势',state.injury+' / 5',state.injury>=3],['noise','噪声',state.noise+' / 10',state.noise>=5]]){const box=text('div','survival-stat'+(warning?' survival-stat-warning':''),'');box.dataset.stat=key;box.append(text('span','survival-stat-label',title),text('strong','survival-stat-value',value));if(['hp','sanity','hunger','thirst'].includes(key)){const track=text('div','survival-progress',''),bar=text('span','','');bar.style.width=state[key]+'%';track.append(bar);box.append(track);}stats.append(box);}app.append(stats);
    }
    function renderEvent(){
      const event=eventFor(state.pending.id),p=panel();p.classList.add('survival-event');p.append(text('div','survival-event-tag',state.pending.source+' / 无额外行动消耗'),text('h3','',event.title),text('p','',event.text));const choices=text('div','survival-choices','');for(const choice of event.choices){const b=button('','choice',choice.id,!canPay(state,choice.cost),'survival-choice');b.dataset.event=event.id;b.append(text('strong','',choice.title),text('small','',choice.detail));choices.append(b);}p.append(choices);return p;
    }
    function renderMap(parent){
      const p=panel('封锁街区 / 六处可探索地点');p.append(text('p','','每次探索消耗 1 行动，噪声 +1、饥饿 +3、口渴 +4。物资按次确定获得；遇险不会吞掉关键材料。最后 1 行动外出时，遇险率额外增加 8 个百分点。'));const grid=text('div','survival-grid','');
      for(const location of LOCATIONS){const visits=state.visits[location.id],empty=visits>=location.loot.length,b=button('','explore',location.id,!!state.pending||state.ap<1||empty,'survival-location'+(empty?' survival-location-empty':'')),heading=text('span','survival-location-title','');heading.append(text('span','survival-location-icon',location.icon),text('span','',location.name));b.append(heading,text('span','survival-location-detail',location.story),text('span','survival-location-detail',empty?'可用物资已全部取回':'带回 '+costText(location.loot[visits])),text('span','survival-location-risk',empty?'探索完毕 / 3 次':'1 行动 · 遇险 '+exploreRisk(state,location)+'% · 剩余 '+(location.loot.length-visits)+' 次'));grid.append(b);}p.append(grid);parent.append(p);
    }
    function renderShelter(parent){
      const p=panel('把临时藏身处变成避难所');p.append(text('p','','每项工程消耗 1 行动。制作、修复和加固的效果会一直保留；储备不足时，可拆解家具补充零件。'));const group=text('div','survival-projects','');
      for(const project of PROJECTS){const complete=project.id==='barricade'?state.upgrades.barricade>=2:project.id==='bandage'?false:state.upgrades[project.id],b=button('','project',project.id,!projectAllowed(state,project),'survival-project');b.append(text('strong','',(complete?'✓ ':'')+project.name+(project.id==='barricade'?'（'+state.upgrades.barricade+'/2 级）':'')),text('small','',project.detail),text('small','',complete?'已经完成':'1 行动 · '+costText(project.cost)));group.append(b);}p.append(group);parent.append(p);
    }
    function renderLog(parent,count){const p=panel('事件记录'+(count===5?' / 最近五条':'')),list=text('ol','survival-log','');for(const entry of state.log.slice(0,count))list.append(text('li','',entry));p.append(list);parent.append(p);}
    function renderEnding(){
      const outcome=OUTCOMES[state.outcome],p=panel();p.append(text('div','survival-kicker','ENDING / '+state.outcome.toUpperCase()),text('h3','survival-ending-title',outcome.title),text('p','',outcome.text));const metrics=text('div','survival-ending-metrics','');for(const [value,label] of [[state.nights,'撑过的夜晚'],[state.signal+'/3','信标定位'],[state.savedPeople,'帮助过的人'],[state.guilt,'未放下的选择']]){const metric=text('div','','');metric.append(text('strong','',value),text('span','',label));metrics.append(metric);}p.append(metrics,text('p','','信任 '+state.trust+' · 最终生命 '+state.hp+' · 最终理智 '+state.sanity+' · '+state.history.length+' 次人物抉择。'+(['community','survivor'].includes(state.outcome)?'完成撤离。':state.outcome==='refuge'?'生存完成，撤离未完成。':'本次撤离失败。')),text('p','survival-footnote','结局与日志已保存在本机。使用游戏窗口的“重新开始”可开启新旅程。'));app.append(p);renderLog(app,80);
    }
    render();if(state?.screen==='ended')api.end(endMessage(),score());
    return {getState:()=>state?clone(state):{version:VERSION,screen:'setup',notice}};
  });
})();
