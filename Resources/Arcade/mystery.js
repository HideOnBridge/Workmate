(function () {
  'use strict';
  const chapters = [
    {title:'第一章 · 被拨快的钟',time:'22:10 · 雾起',goal:'先核对目击时间与钥匙记录。证词只是起点，两份独立证据才能支持推理。'},
    {title:'第二章 · 水面以下',time:'23:00 · 封港',goal:'追查失踪背后的运输记录，并寻找定位林岚的线索。未调查的旧地点仍可返回。'},
    {title:'第三章 · 潮水之前',time:'00:10 · 涨潮',goal:'关联敲击与水道图，准备救援、备份证据，再做最后决定。没有实时倒计时，请从容阅读。'}
  ];
  const clues = {
    ferry:{title:'渡船离岸单',source:'旧码头 · 客观记录',text:'最后一班渡船在 21:20 离岸，签字与岸边标准钟一致。唐禾说，看见红雨衣时，船正鸣第二声汽笛。'},
    watch:{title:'唐禾的怀表',source:'钟楼 · 待校准证词',text:'唐禾坚持目击时间为 21:40。但他的怀表比钟楼标准钟快了整整二十分钟，表盖里还有未取走的校时纸条。红雨衣的主人也未能辨认。'},
    keybook:{title:'夜间借钥登记',source:'档案馆门厅 · 签名记录',text:'港务调度周砚于 21:05 借走旧泵房的黄铜钥匙，22:00 归还。登记员确认本人签字。沈医生持有的是银色诊所钥匙。'},
    clinic:{title:'诊所值班簿',source:'诊所 · 尚待交叉核验',text:'21:10—21:35，沈医生在东岸诊所处理急症，两位护士签了名。但他否认接触港口药品，显然仍有所隐瞒。'},
    medicine:{title:'免费药品收据',source:'茶铺 · 独立送货凭证',text:'茶铺老板在 21:20 送药到东岸诊所，收据上有两位护士和沈医生的当场签字。沈隐瞒的是替患病工人收取未经批准的捐赠药物。'},
    brass:{title:'新鲜的黄铜擦痕',source:'档案馆内库 · 物证',text:'林岚桌上的纸条写着“他拿泵房钥匙来找我”。桌角的黄铜擦痕仍新鲜。门厅登记簿可以核对当晚持有这把钥匙的人。'},
    manifest:{title:'撕裂的货运清单',source:'海关旧仓 · 财务痕迹',text:'编号 K-17 的废液被记为“净水材料”，承运签批为周砚。林岚在副页注明：原件正在被逐页替换，须与独立水样报告比对。'},
    lab:{title:'封存水样报告',source:'水样站 · 独立检测',text:'排水口检出与 K-17 废液一致的成分，足以解释居民的症状。报告有采样封签和复核人，证明货运清单中的品名不实。'},
    canal:{title:'旧水道检修图',source:'排水闸 · 空间证据',text:'旧泵房有三节等长铁管，声响每隔三拍会产生一次短回声。北侧检修通道可进入，但涨潮后必须系绳并切断旧电源。'},
    testimony:{title:'唐禾补录的证言',source:'电话间 · 有限目击',text:'校过表后，唐禾承认没看清红雨衣的人。他只确定林岚走向北侧水道。这个修正有用，却不足以单独指认凶手。'},
    tapping:{title:'三短一停的敲击',source:'北堤 · 可重复观测',text:'堤下传来三次等间隔敲击，最后有一次短回声。你用石头回应，敲击随之停止又重复——那是人的求救，源头需要与水道结构核对。'},
    tide:{title:'灯塔的潮汐便笺',source:'灯塔 · 风险提示',text:'旧泵房电源闸在北入口；救援绳须固定在船坞石柱。独自贸然下水不会更快。纸背还有林岚写的字：“请让他们知道，不是水里有鬼。”'}
  };
  const scenes = [
    {id:'pier',chapter:0,name:'旧码头',hint:'核对渡船的准确离岸时间',clue:'ferry',title:'第二声汽笛',body:'夜雾压得很低。档案员林岚寄给你的信只写了两句话：“如果我不见了，别相信港里的钟。去找原本不该存在的那页纸。”渡船已停航，值班老人仍守着登船簿。他记得汽笛响时，有个人把红雨衣拉得很高。',result:'老人交出签字的离岸单：时间是 21:20。眼睛会看错，签过字的标准钟记录更值得追查。'},
    {id:'clocktower',chapter:0,name:'钟楼',hint:'检查目击者唐禾的计时工具',clue:'watch',title:'快了二十分钟',body:'快递员唐禾缩在钟楼门边，反复说自己在 21:40 看见林岚跟着红雨衣走了。“我还专门看了表。”他的手盖着表盘，像是怕某个时间从里面逃出来。你请他把怀表放在标准钟下。',result:'怀表快了二十分钟。唐禾并未刻意说谎，但时间需要校准；红雨衣也还不能用来定罪。'},
    {id:'entrance',chapter:0,name:'档案馆门厅',hint:'查询旧泵房钥匙的借用人',clue:'keybook',title:'借走又归还',body:'门厅玻璃蒙着水汽，钥匙柜却擦得很干净。登记员说，周砚以“检修排水”为由借了旧泵房钥匙，又按时归还。“程序上没有问题。”他低头补了一句。程序总比一个人的下落更容易解释。',result:'你抄下 21:05 借出、22:00 归还的记录与签名。钥匙归还不等于那一小时什么也没发生。'},
    {id:'clinic',chapter:0,name:'东岸诊所',hint:'核对沈医生的时间线与隐瞒',clue:'clinic',title:'没有说完的话',body:'沈医生正在给一名咳嗽的船工听诊。他说没去过码头，提到港口运来的药时却立刻改口。值班簿显示他一直在诊所，但如果只有同事签名，这份不在场证明仍值得交叉核验。',result:'值班簿已抄录。他确实有所隐瞒，但隐瞒本身不等于带走了林岚。'},
    {id:'teahouse',chapter:0,name:'街角茶铺',hint:'查明诊所那笔药品的来路',clue:'medicine',title:'不肯收钱的药',body:'茶铺老板倒了一杯热水，说患病工人越来越多。沈医生私下募集药品，担心手续不齐导致停诊，所以不肯承认。老板从账本里翻出收据：“我到的时候，医生和两个护士都在。”',result:'收据提供诊所以外的独立核验。可以在推理板中，把它与值班簿关联。'},
    {id:'archive',chapter:1,name:'档案馆内库',hint:'检查林岚失踪前的实物痕迹',clue:'brass',title:'桌边的金属粉',body:'内库没有打斗后的凌乱，只有一把椅子倒向门口。林岚的便条压在抽屉底下，字写到最后突然向上一划。桌角留着一道新鲜的金色擦痕。她没能写下名字，却写下了来人手里的钥匙。',result:'便条与黄铜痕迹已记录。可以对照借钥登记，核对当晚谁有机会把林岚带进旧泵房。'},
    {id:'customs',chapter:1,name:'海关旧仓',hint:'寻找林岚提到的原始货单',clue:'manifest',title:'不该存在的副页',body:'周砚在电话里称林岚是“自己压力太大离开的”。旧仓废纸篓里却有刚撕下的清单。K-17 品名被改成净水材料，签批人与门厅登记簿同名。林岚留下了一张带原始编号的副页。',result:'货单已拼好。它还需要独立检测来说明，这批“净水材料”究竟是什么。'},
    {id:'waterlab',chapter:1,name:'水样站',hint:'用独立报告核验运输内容',clue:'lab',title:'水里没有鬼',body:'技术员说，怪声和居民的症状被传成了“水鬼”。但水样不会编故事：排水口成分与 K-17 废液一致。林岚失踪前来过，要求保留带封签的报告，免得原始记录再次消失。',result:'报告与货单若能关联，就能说明掩盖污染的动机。传言并不是解释。'},
    {id:'canalgate',chapter:1,name:'旧排水闸',hint:'辨认水道回声与救援入口',clue:'canal',title:'三节铁管',body:'闸门旁的检修图把港区连成一张看不见的网。最北边的旧泵房有三节等长铁管。图上红字写着：北侧检修口可通行，涨潮时须切电、系绳，严禁独自涉水。',result:'结构与安全标记已抄录。现在还不能确定林岚在里面，需要能对应的求救信号。'},
    {id:'telephone',chapter:1,name:'公用电话间',hint:'让目击者修正未经核实的说法',clue:'testimony',title:'撤回一个名字',body:'唐禾来电，说有人让他坚称红雨衣就是沈医生。他承认，雾里根本看不清脸。他愿意修正证词，只确认林岚去了北侧。你告诉他：说“不知道”同样可以帮助调查。',result:'补录证言已收存。它能补充方向，不能替代钥匙、时间和污染记录的证据链。'},
    {id:'northbank',chapter:2,name:'北堤',hint:'聆听并回应堤下的求救信号',clue:'tapping',title:'有人在回应',body:'你刚以为港口安静下来，脚下就传来敲击：三短，一停，末尾有个短回声。你敲两下石栏，水下声响停了片刻，再次重复相同节奏。那不是潮水，也不是传言中的东西。有人还活着。',result:'求救位置可以通过水道结构确定。在推理板关联“三短一停的敲击”与“旧水道检修图”。'},
    {id:'boathouse',chapter:2,name:'救援船坞',hint:'准备绳索、切电工具与协作人员',flag:'gear',title:'先把绳结系好',body:'船坞管理员愿意帮忙，但拒绝让你独自下水。你们把绳索固定在石柱，找到旧泵房断电扳手，约定三次拉绳为撤退信号。准备花掉一点时间，却能让两个人都有机会回来。',result:'救援准备完成：绳索固定、切电工具齐备，还有留在岸上的协作人员。定位后即可尝试救人。'},
    {id:'telegraph',chapter:2,name:'封港电报室',hint:'给调查资料制作异地副本',flag:'backedUp',title:'第二份原件',body:'电报员仍在等最后的封港通告。你把已收集的资料及之后整理的调查笔记纳入交接，分送外港检查站和灯塔。周砚能换掉一页纸，却不能再让整件事悄悄消失。',result:'证据副本已封存，后续笔记会一并补录。即使原件被毁，也有人知道从哪里重新查起。'},
    {id:'shelter',chapter:2,name:'避潮站',hint:'让目击者留在有人的安全地点',flag:'witnessSafe',title:'亮着灯的房间',body:'唐禾不敢回家。你把他带到避潮站，请管理员登记名字，让他留下。沈医生也在这里给船工分药。今晚每个人都在害怕，但至少这间屋子的门会从里面打开。',result:'目击者已安置。他不必独自承担修正证言的恐惧；最终回顾会记下这件事。'},
    {id:'lighthouse',chapter:2,name:'旧灯塔',hint:'核对涨潮风险与林岚留下的提示',clue:'tide',title:'最后一页便笺',body:'灯塔管理员的潮汐便笺标出船坞石柱和北侧电闸。背面是林岚写的话：“请让他们知道，不是水里有鬼。”塔灯扫过雾面，像把一页旧纸缓缓翻过。',result:'便笺确认了救援准备的必要。它不提供新的指控，只提醒你别在最后一步用勇敢代替计划。'}
  ];
  const deductions = {
    timeline:{title:'目击发生在 21:20，而非 21:40',pair:['ferry','watch'],explanation:'目击与第二声汽笛同时；离岸单为 21:20，唐禾的怀表快二十分钟。'},
    access:{title:'周砚持有带走林岚的那把钥匙',pair:['keybook','brass'],explanation:'林岚便条与黄铜擦痕对应泵房钥匙，登记显示事发时钥匙在周砚手中。'},
    motive:{title:'失踪与掩盖 K-17 污染有关',pair:['manifest','lab'],explanation:'货单伪报了 K-17 品名，独立水样证明它是污染源。林岚保留的原件威胁到了这条运输链。'},
    location:{title:'求救声来自北侧旧泵房',pair:['canal','tapping'],explanation:'三段等长铁管的短回声与堤下敲击一致，北侧检修口可进入旧泵房。'},
    doctor:{title:'沈医生在目击时留在东岸诊所',pair:['clinic','medicine'],explanation:'值班簿与独立收据共同覆盖 21:20。他隐瞒捐赠药物，不能据此认定他带走林岚。'}
  };
  const people = [
    ['林岚','失踪的档案员','发现货单被替换，试图留下原始记录。她寄来的信是起点。目标：找到她，也弄清她想保护的事实。'],
    ['周砚','港务调度','声称失踪是“压力所致”，掌握钥匙与运输权限。指控需要时间、机会和动机互相支持。'],
    ['沈医生','东岸诊所医生','对药品来源有所隐瞒，也在照顾患病工人。查明他隐瞒的具体内容，避免把可疑直接当成有罪。'],
    ['唐禾','快递员与目击者','害怕犯错，也害怕报复。表可能不准，雾中的脸可能认错；愿意修正的证词比坚持细节更有价值。']
  ];
  const decisionLabels = {rescue:'带队救出林岚',expose:'优先公开周砚的材料','accuse-doctor':'指控沈医生带走林岚',withdraw:'撤到避潮站，交接调查'};
  const clone = value => JSON.parse(JSON.stringify(value));
  const all = (items,wanted) => wanted.every(x => items.includes(x));
  const sameSet = (a,b) => a.length === b.length && all(a,b);
  const isList = (list,allowed,max=allowed.length) => Array.isArray(list) && list.length <= max && new Set(list).size === list.length && list.every(x => typeof x === 'string' && allowed.includes(x));
  function initialState() {
    return {version:1,chapter:0,actions:4,visited:[],clues:[],deductions:[],mistakes:[],selected:[],gear:false,backedUp:false,witnessSafe:false,scene:'pier',view:'story',message:'每章增加 4 次行动，共 12 次；调查地点或错误推理消耗 1 次。阅读与正确关联不消耗行动。未用行动可保留，旧地点可返回。',logs:['22:10｜收到林岚的信。目标：找到她，并保住失踪背后的原始记录。'],ending:null,decision:null};
  }
  function endingFor(s,decision) {
    const core = all(s.deductions,['timeline','access','motive']);
    let r;
    if (decision === 'rescue') {
      if (!s.deductions.includes('location')) r={id:'lost-route',title:'结局 · 漫长的敲门',text:'你带人沿北堤搜寻，却没能把敲击与水道结构对应。潮水封住入口，救援只能撤回。林岚下落仍未确认。你留下记录，等待天亮后的专业搜救；这一次，缺失的是能付诸行动的位置。',bonus:40};
      else if (!s.gear) r={id:'tide',title:'结局 · 潮线之前',text:'你找到旧泵房，但没有固定绳索与切电工具。水位逼近配电箱，岸上的人只能把你拉回。你带回准确位置，林岚仍等待正式救援。知道答案，并不能代替把人带回来的准备。',bonus:80};
      else if (core && s.backedUp) r={id:'truth',title:'结局 · 雾散之后',text:'你们切断旧电源，用绳索把困在检修台上的林岚带回岸上。校准的时间、借钥记录和 K-17 报告构成互相支持的证据链；封存副本让周砚无法再替换原件。天亮后，他因非法拘禁与污染掩盖接受调查，林岚补全了证言。港口依然需要漫长的清理，但水里没有鬼。',bonus:500};
      else r={id:'rescue',title:'结局 · 灯塔下的证人',text:'你们按水道图找到林岚，切电、系绳，把她带回岸上。她活了下来。但证据链尚未完整，或原件没有异地备份，周砚争取到了否认与拖延的余地。你救回了能继续讲述的人，案件将在日后继续。',bonus:260};
    } else if (decision === 'expose') {
      r=core && s.backedUp
        ? {id:'exposed',title:'结局 · 黎明的公开信',text:'你把校准时间、钥匙归属和污染报告交给检查站，副本已经封存，周砚无法用一纸声明抹去事实。调查与专业搜救同时启动，但你未能带队在涨潮前进入泵房；截至清晨，林岚状态仍未确认。事实被保住了，这并不能自动填平一个人的缺席。',bonus:220}
        : {id:'unproven',title:'结局 · 被撕掉的一页',text:'你公开指控周砚，但尚未形成完整证据链，或没有独立核查的副本。他以记录不全为由否认。怀疑也许接近真相，判断却走在证据前面。案件已登记，林岚的下落等待后续搜救。',bonus:40};
    } else if (decision === 'accuse-doctor') {
      r={id:'wrongful',title:'结局 · 雾中的替罪者',text:'你把沈医生的隐瞒当成了带走林岚的证明。他被带走问询，诊所暂时停诊。随后收据与值班记录核实了他在 21:20 的去向，问询撤销。被浪费的夜晚不会回来，真正掌握钥匙与货单的人获得了时间。',bonus:0};
    } else {
      r={id:'retreat',title:'结局 · 带雾的清晨',text:s.backedUp?'你承认自己无法独自完成搜救，把副本交给检查站，带在场的人撤到避潮站。专业人员会继续调查。留下能够接续的线索同样是一种责任。林岚状态仍待确认。':'你带笔记撤到避潮站。没有人再进入危险水道，林岚状态仍待确认。原件只在你手里，天亮后应交给能够接续调查的人。',bonus:60};
    }
    const safety=s.witnessSafe?'唐禾留在亮灯的避潮站，补录证言没有再次被恐惧吞没。':'唐禾最终离开雾港；没有安全安置的安排，他仍担心有人找上门。';
    return {...r,text:r.text+'\n\n'+safety+'\n\n'+(s.mistakes.length?'调查中有 '+s.mistakes.length+' 次证据不足的推理，耗用同等数量的行动。可在日志中复盘。':'你没有把未经支持的关联写成事实。')};
  }
  function scoreFor(s) {
    return Math.max(0,s.clues.length*20+s.deductions.length*70+(s.gear?30:0)+(s.backedUp?30:0)+(s.witnessSafe?30:0)+(s.ending?endingFor(s,s.decision).bonus:0)-s.mistakes.length*30);
  }
  function restore(raw) {
    try {
      if (!raw || raw.version!==1 || !Number.isInteger(raw.chapter) || raw.chapter<0 || raw.chapter>2 || !Number.isInteger(raw.actions) || raw.actions<0 || raw.actions>12) return initialState();
      if (!isList(raw.visited,scenes.map(x=>x.id)) || raw.visited.some(id=>scenes.find(x=>x.id===id).chapter>raw.chapter)) return initialState();
      const expected=scenes.filter(x=>raw.visited.includes(x.id)&&x.clue).map(x=>x.clue);
      if (!isList(raw.clues,Object.keys(clues)) || !sameSet(raw.clues,expected) || !isList(raw.deductions,Object.keys(deductions))) return initialState();
      if (raw.deductions.some(id=>!all(raw.clues,deductions[id].pair)) || !isList(raw.selected,raw.clues,2)) return initialState();
      if (!Array.isArray(raw.mistakes) || raw.mistakes.length>12 || new Set(raw.mistakes).size!==raw.mistakes.length) return initialState();
      for (const signature of raw.mistakes) {
        if (typeof signature!=='string') return initialState();
        const [claim,a,b,extra]=signature.split(':');
        if (!deductions[claim] || !raw.clues.includes(a) || !raw.clues.includes(b) || a===b || extra!==undefined || sameSet([a,b],deductions[claim].pair)) return initialState();
      }
      if (raw.actions!==4*(raw.chapter+1)-raw.visited.length-raw.mistakes.length) return initialState();
      for (const flag of ['gear','backedUp','witnessSafe']) if (raw[flag]!==raw.visited.includes(scenes.find(x=>x.flag===flag).id)) return initialState();
      if (!scenes.some(x=>x.id===raw.scene&&x.chapter<=raw.chapter) || !['story','evidence','people','journal'].includes(raw.view)) return initialState();
      if (typeof raw.message!=='string' || raw.message.length>800 || !Array.isArray(raw.logs) || raw.logs.length>100 || raw.logs.some(x=>typeof x!=='string'||x.length>800)) return initialState();
      if (raw.ending!==null && (raw.chapter!==2 || !Object.hasOwn(decisionLabels,raw.decision) || endingFor(raw,raw.decision).id!==raw.ending)) return initialState();
      if (raw.ending===null && raw.decision!==null) return initialState();
      return clone(Object.fromEntries(Object.keys(initialState()).map(key=>[key,raw[key]])));
    } catch (_) { return initialState(); }
  }
  function transition(state,event) {
    if (state.ending || !event || typeof event.type!=='string') return state;
    const s=clone(state), log=text=>s.logs.push(chapters[s.chapter].time+'｜'+text);
    if (event.type==='scene') {
      if (!scenes.some(x=>x.id===event.id&&x.chapter<=s.chapter)) return state;
      s.scene=event.id;s.view='story';
    } else if (event.type==='view') {
      if (!['story','evidence','people','journal'].includes(event.id)) return state;s.view=event.id;
    } else if (event.type==='investigate') {
      const scene=scenes.find(x=>x.id===s.scene);
      if (!scene || scene.chapter>s.chapter || s.visited.includes(scene.id) || s.actions<=0) return state;
      s.actions--;s.visited.push(scene.id);if(scene.clue)s.clues.push(scene.clue);if(scene.flag)s[scene.flag]=true;
      s.message=scene.result;log('调查「'+scene.name+'」：'+scene.result);
    } else if (event.type==='select') {
      if (!s.clues.includes(event.id)) return state;
      if (s.selected.includes(event.id))s.selected=s.selected.filter(x=>x!==event.id);
      else if(s.selected.length<2)s.selected.push(event.id);
      else s.message='已选两条线索。请先取消其中一条，再选择新的线索。';
    } else if (event.type==='clear') s.selected=[];
    else if (event.type==='link') {
      const claim=deductions[event.id];
      if (!claim || s.deductions.includes(event.id) || s.selected.length!==2) return state;
      if (sameSet(s.selected,claim.pair)) {
        s.deductions.push(event.id);s.selected=[];s.message='推理成立：'+claim.explanation;log('推理成立：'+claim.title+'。'+claim.explanation);
      } else {
        const signature=[event.id,...s.selected.slice().sort()].join(':');
        if(s.mistakes.includes(signature))s.message='这组关联已记录为证据不足，不再重复耗费行动。请重新查看原文。';
        else if(s.actions<=0)s.message='行动已用完，无法核查新的错误猜想。正确关联仍可完成，也可进入下一章或做最后决定。';
        else {s.actions--;s.mistakes.push(signature);s.message='证据不足，核查消耗 1 行动。两条线索无法共同证明该结论；请检查时间、物件、编号或回声是否真正对应。';log('未成立：'+clues[s.selected[0]].title+' ＋ '+clues[s.selected[1]].title+' → '+claim.title);}
      }
    } else if (event.type==='advance') {
      if(s.chapter>=2)return state;s.chapter++;s.actions+=4;s.scene=scenes.find(x=>x.chapter===s.chapter).id;s.view='story';s.selected=[];
      s.message='新地点已开放，增加 4 行动。未调查的旧地点仍可返回。';log('进入'+chapters[s.chapter].title+'，增加 4 行动。');
    } else if (event.type==='decide') {
      if(s.chapter!==2 || !Object.hasOwn(decisionLabels,event.id))return state;
      s.decision=event.id;s.ending=endingFor(s,event.id).id;s.view='story';s.selected=[];log('最后决定：'+decisionLabels[event.id]);
    } else return state;
    return s;
  }
  Arcade.rules.mystery={initialState,restore,transition,endingFor,scoreFor,chapters,scenes,clues,deductions};
  // All input goes through the shell's pause/finish guard. No wall-clock timers are used.
  Arcade.register('nightarchive',api=>{
    const saved=api.load?api.load():null;
    let state=restore(saved);
    const app=api.el('div','mystery-app');api.root.append(app);
    const header=api.el('header','mystery-header');
    header.append(api.el('span','mystery-eyebrow','原创互动案件 · 悬疑 / 剧情选择'),api.el('h2','mystery-title','雾港来信'),api.el('p','mystery-subtitle','失踪的人、被改写的货单，还有水面以下的敲门声。'));
    const warning=api.el('p','mystery-content-note','内容提示：失踪、拘禁暗示、环境污染与压抑氛围，无血腥画面。可随时暂停或退出；调查会自动保存。');
    const stats=api.el('div','mystery-stats'),chapterLabel=api.el('strong'),actionsLabel=api.el('span'),progressLabel=api.el('span');stats.append(chapterLabel,actionsLabel,progressLabel);
    const goal=api.el('p','mystery-goal'),tabs=api.el('nav','mystery-tabs'),panels={},tabButtons={};tabs.setAttribute('aria-label','案件页面');
    function button(text,action,handler,className='') {const b=api.button(text,handler,'mystery-button '+className);b.dataset.action=action;return b;}
    function dispatch(event) {
      const next=transition(state,event);if(next===state)return;state=next;api.save?.(state);render();
      if(state.ending){const ending=endingFor(state,state.decision);api.end(ending.title+'：'+ending.text+' 本局已保存，可查看下方案件复盘。',scoreFor(state));}
    }
    for(const [id,label] of [['story','调查现场'],['evidence','线索与推理'],['people','人物档案'],['journal','调查日志']]) {
      tabButtons[id]=button(label,'tab-'+id,()=>dispatch({type:'view',id}));tabs.append(tabButtons[id]);
      panels[id]=api.el('section','mystery-panel mystery-'+id);panels[id].setAttribute('aria-label',label);
    }
    app.append(header,warning,stats,goal,tabs,...Object.values(panels));
    const stage=api.el('div','mystery-stage'),map=api.el('aside','mystery-map'),scenePanel=api.el('article','mystery-scene'),sceneButtons={};map.append(api.el('h3','','可前往的地点'));
    for(const scene of scenes) {const b=button(scene.name,'scene-'+scene.id,()=>dispatch({type:'scene',id:scene.id}),'mystery-location');b.title=scene.hint;sceneButtons[scene.id]=b;map.append(b);}
    const sceneKicker=api.el('p','mystery-eyebrow'),sceneTitle=api.el('h3'),sceneBody=api.el('p','mystery-prose'),sceneHint=api.el('p','mystery-hint');
    const investigate=button('调查此处 · 1 行动','investigate',()=>dispatch({type:'investigate'}),'mystery-primary'),feedback=api.el('p','mystery-feedback');feedback.setAttribute('aria-live','polite');
    scenePanel.append(sceneKicker,sceneTitle,sceneBody,sceneHint,investigate,feedback);stage.append(map,scenePanel);panels.story.append(stage);
    const advanceBox=api.el('div','mystery-advance'),advance=button('前往下一章 · 增加 4 行动','advance',()=>dispatch({type:'advance'}));
    advanceBox.append(api.el('p','','每章增加 4 行动，总共 12 次。可以保留剩余行动进入下一章，也可返回旧地点。'),advance);panels.story.append(advanceBox);
    const decisionBox=api.el('section','mystery-decisions'),readiness=api.el('p','mystery-readiness'),decisionButtons={};
    decisionBox.append(api.el('h3','','最后决定'),api.el('p','','以下选择结束本局。只有查明的事实与完成的准备会影响结局。'),readiness);
    const details={rescue:'需要确定位置与救援准备；完整证据和备份会改变后续。',expose:'需要时间、钥匙、动机的完整推理与证据备份。','accuse-doctor':'这是正式指控。隐瞒与传言不等于已证明他的行为。',withdraw:'等待专业搜救；备份决定交接是否可靠。'};
    for(const [id,label] of Object.entries(decisionLabels)) {const item=api.el('div','mystery-decision'),b=button(label,'decide-'+id,()=>dispatch({type:'decide',id}));decisionButtons[id]=b;item.append(b,api.el('p','',details[id]));decisionBox.append(item);}panels.story.append(decisionBox);
    panels.evidence.append(api.el('h3','','让事实互相支持'),api.el('p','mystery-instructions','选中两条已获取线索，再选择能共同证明的结论。正确关联不花行动；新的错误关联消耗 1 行动。原文给出时间、物件、编号或空间的对应关系。'));
    const evidenceGrid=api.el('div','mystery-evidence-grid'),clueButtons={};
    for(const [id,clue] of Object.entries(clues)) {const b=button('','clue-'+id,()=>dispatch({type:'select',id}),'mystery-clue');b.append(api.el('strong','',clue.title),api.el('small','',clue.source),api.el('span','',clue.text));b.setAttribute('aria-pressed','false');clueButtons[id]=b;evidenceGrid.append(b);}
    const empty=api.el('p','mystery-empty','还没有线索。先选择地点，再点击“调查此处”。'),selection=api.el('p','mystery-selection');selection.setAttribute('aria-live','polite');
    const clear=button('取消选择','clear',()=>dispatch({type:'clear'})),claims=api.el('div','mystery-claims'),deductionButtons={},deductionNotes={};
    for(const [id,d] of Object.entries(deductions)) {const row=api.el('div','mystery-claim'),b=button(d.title,'link-'+id,()=>dispatch({type:'link',id})),note=api.el('p','mystery-deduction-note');deductionButtons[id]=b;deductionNotes[id]=note;row.append(b,note);claims.append(row);}
    const evidenceFeedback=api.el('p','mystery-feedback');evidenceFeedback.setAttribute('aria-live','polite');panels.evidence.append(empty,evidenceGrid,selection,clear,claims,evidenceFeedback);
    panels.people.append(api.el('h3','','每个人都有动机，也有未说完的话'));const peopleGrid=api.el('div','mystery-people-grid');
    for(const [name,role,text] of people) {const card=api.el('article','mystery-person');card.append(api.el('h4','',name),api.el('small','',role),api.el('p','',text));peopleGrid.append(card);}panels.people.append(peopleGrid);
    panels.journal.append(api.el('h3','','案件回顾'),api.el('p','','保留调查、推理与未成立的关联。时间是章节时段，阅读不会让潮水自动推进。'));const logList=api.el('ol','mystery-log');panels.journal.append(logList);
    const endingPanel=api.el('article','mystery-ending'),endingTitle=api.el('h3'),endingText=api.el('p','mystery-prose'),endingReview=api.el('p','mystery-review');endingPanel.append(endingTitle,endingText,endingReview,api.el('p','','结局、线索与日志已保存。重新打开可复盘；使用上方“重开”开始另一条路线。'));app.append(endingPanel);
    function render() {
      const scene=scenes.find(x=>x.id===state.scene),finished=Boolean(state.ending);
      chapterLabel.textContent=chapters[state.chapter].title;actionsLabel.textContent='剩余行动 '+state.actions+' / 总额 12';progressLabel.textContent='线索 '+state.clues.length+' / 12 · 已验证推理 '+state.deductions.length+' / 5';goal.textContent=chapters[state.chapter].goal;
      for(const [id,panel] of Object.entries(panels)) {panel.hidden=finished?id==='story':state.view!==id;tabButtons[id].classList.toggle('mystery-active',state.view===id);tabButtons[id].setAttribute('aria-current',state.view===id?'page':'false');tabButtons[id].disabled=finished;}
      for(const item of scenes) {const b=sceneButtons[item.id];b.hidden=item.chapter>state.chapter;b.disabled=finished||item.chapter>state.chapter;b.textContent=(state.visited.includes(item.id)?'✓ ':'')+item.name;b.classList.toggle('mystery-active',state.scene===item.id);}
      sceneKicker.textContent=chapters[scene.chapter].time+' · '+scene.name;sceneTitle.textContent=scene.title;sceneBody.textContent=scene.body;sceneHint.textContent='调查目标：'+scene.hint;
      investigate.disabled=finished||state.actions<=0||state.visited.includes(scene.id);investigate.textContent=state.visited.includes(scene.id)?'已调查 · 记录已保存':state.actions>0?'调查此处 · 1 行动':'行动已用完';feedback.textContent=state.message;evidenceFeedback.textContent=state.message;
      advanceBox.hidden=state.chapter===2;advance.disabled=finished||state.chapter===2;decisionBox.hidden=state.chapter!==2;for(const b of Object.values(decisionButtons))b.disabled=finished||state.chapter!==2;
      readiness.textContent='救援定位：'+(state.deductions.includes('location')?'已确定':'未验证')+' · 救援准备：'+(state.gear?'齐备':'未做')+' · 指控证据链：'+(all(state.deductions,['timeline','access','motive'])?'完整':'不完整')+' · 资料备份：'+(state.backedUp?'已封存':'未做');
      empty.hidden=state.clues.length>0;for(const [id,b] of Object.entries(clueButtons)) {const selected=state.selected.includes(id);b.hidden=!state.clues.includes(id);b.disabled=finished||!state.clues.includes(id);b.classList.toggle('mystery-selected',selected);b.setAttribute('aria-pressed',String(selected));}
      selection.textContent='已选 '+state.selected.length+' / 2'+(state.selected.length?'：'+state.selected.map(id=>clues[id].title).join(' ＋ '):' · 先选择两条线索');clear.disabled=finished||!state.selected.length;
      for(const [id,b] of Object.entries(deductionButtons)) {const verified=state.deductions.includes(id);b.textContent=(verified?'✓ 已验证：':'尝试证明：')+deductions[id].title;b.disabled=finished||verified||state.selected.length!==2;b.classList.toggle('mystery-verified',verified);deductionNotes[id].textContent=verified?deductions[id].explanation:'尚未验证；选择能互相核对的两份证据。';}
      logList.replaceChildren(...state.logs.map(text=>api.el('li','',text)));endingPanel.hidden=!finished;
      if(finished) {const ending=endingFor(state,state.decision);endingTitle.textContent=ending.title;endingText.textContent=ending.text;endingReview.textContent='完成 '+state.visited.length+' / 15 个地点 · '+state.clues.length+' 条线索 · '+state.deductions.length+' 条可靠推理 · '+state.mistakes.length+' 次错误核查 · 本局 '+scoreFor(state)+' 分。';}
      api.score(scoreFor(state));api.status(finished?endingFor(state,state.decision).title:chapters[state.chapter].title+' · 余 '+state.actions+' 行动 · 自动存档');
    }
    api.save?.(state);render();
    if(state.ending) {const ending=endingFor(state,state.decision);api.end(ending.title+'：'+ending.text+' 结局与复盘已恢复。',scoreFor(state));}
    return {getState:()=>clone(state)};
  });
})();
