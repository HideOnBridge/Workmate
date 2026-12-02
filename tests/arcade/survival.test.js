'use strict';
const test=require('node:test');
const assert=require('node:assert/strict');
const {createGame,Arcade}=require('./harness');
const rules=Arcade.rules.survival;

function click(g,action){
  const button=g.root.querySelector('[data-action="'+action+'"]');
  assert.ok(button,'button '+action+' exists');assert.equal(button.disabled,false,'button '+action+' enabled');g.click(button);
}
function start(seed=1,difficulty='normal',options={}){const g=createGame('blackout',{seed,...options});click(g,'start-'+difficulty);return g;}
function choices(g,kind=g.survivalPolicy||'careful'){
  let guard=0;while(g.snapshot().pending&&g.phase==='playing'){
    assert.ok(guard++<4);const s=g.snapshot(),id=s.pending.id,i=s.inventory;
    const careful={child:i.meds>1?'help':'refuse',technician:i.food>3&&i.water>3?'host':'refuse',voice:s.upgrades.radio&&i.wire>0?'verify':'unplug',warehouse:'leave',darkroom:i.cloth>0?'rope':'leave',flood:i.scrap>6?'valve':'seal',guard:i.meds>1?'treat':i.water>3?'water':'leave',rations:i.food>4?'share':i.scrap>5?'secure':'chase',names:i.food>4?'return':'copy',cough:i.cloth>0?'isolate':i.meds>0?'medicine':'ignore',beacon:'analyze',family:i.water>5?'supply':'mark',generator:i.fuel>0?'trade':'refuse',boat:i.meds>1?'donate':'listen'};
    const careless={child:'refuse',technician:'refuse',voice:'unplug',warehouse:'force',darkroom:'reach',flood:'carry',guard:'leave',rations:'chase',names:'burn',cough:'ignore',beacon:'warn',family:'leave',generator:'refuse',boat:'listen'};
    const selfish={child:'refuse',technician:'refuse',voice:'unplug',warehouse:'leave',darkroom:'leave',flood:'seal',guard:i.water>2?'water':'leave',rations:i.scrap>3?'secure':'chase',names:'copy',cough:i.cloth>0?'isolate':i.meds>0?'medicine':'ignore',beacon:'analyze',family:'leave',generator:'refuse',boat:'listen'};
    click(g,'choice-'+(kind==='careful'?careful[id]:kind==='selfish'?selfish[id]:careless[id]));
  }
}
function action(g,id,value){
  choices(g);if(g.phase!=='playing')return;
  if(id==='project')click(g,'tab-shelter');if(id==='explore')click(g,'tab-map');
  click(g,id+(value?'-'+value:''));choices(g);
}
function victory(seed=1,options={}){
  const g=options.game||start(seed,'normal',options);if(options.policy)g.survivalPolicy=options.policy;
  let turns=0;
  while(g.phase==='playing'){
    assert.ok(turns++<100,'campaign must make progress');choices(g);if(g.phase!=='playing')break;
    const s=g.snapshot(),i=s.inventory,u=s.upgrades,left=8-s.day;
    if(s.ap===0){action(g,'night');continue;}
    if((s.injury>=2||s.hp<=52)&&i.meds>0){action(g,'heal');continue;}
    if(!u.power||!u.antenna||!u.radio){
      if(!u.power&&i.cell<1){action(g,'explore',s.visits.substation<3?'substation':'tower');continue;}
      const next=!u.power?'power':!u.antenna?'antenna':'radio',cost=next==='power'?{scrap:2,cell:1}:next==='antenna'?{scrap:2,wire:2}:{scrap:2,wire:1};
      if(i.wire<(cost.wire||0)){action(g,'explore',s.visits.hardware<3?'hardware':'tower');continue;}
      if(i.scrap<cost.scrap){action(g,'salvage');continue;}action(g,'project',next);continue;
    }
    if(s.signal<3&&s.lastSignalDay!==s.day){action(g,'transmit');continue;}
    if(!u.barricade&&i.scrap>=3){action(g,'project','barricade');continue;}
    if(i.food<left&&s.visits.market<3){action(g,'explore','market');continue;}
    if(i.water<left&&s.visits.clinic<3){action(g,'explore','clinic');continue;}
    if(!u.cot&&i.scrap>=3){action(g,'project','cot');continue;}
    if(s.hp<=75&&i.meds>0&&s.injury>0){action(g,'heal');continue;}
    action(g,'rest');
  }
  return g;
}

test('blackout starts at a difficulty choice, exposes truthful previews and complete JSON state',()=>{
  const g=createGame('blackout',{seed:10});assert.equal(g.snapshot().screen,'setup');assert.match(g.root.textContent,/生存压力/);
  click(g,'start-normal');const s=g.snapshot();assert.equal(s.ap,4);assert.equal(s.inventory.food,7);assert.equal(rules.validSave(s),true);
  choices(g);assert.equal(g.root.querySelectorAll('.survival-location').length,6);assert.match(g.root.textContent,/物资按次确定获得/);assert.match(g.root.textContent,/侵扰率/);assert.doesNotThrow(()=>JSON.stringify(g.snapshot()));g.dispose();
});

test('exploration charges exactly one action and grants disclosed loot even on an accident',()=>{
  let injurySeen=false;for(let seed=1;seed<=40;seed++){
    const g=start(seed);choices(g);const before=g.snapshot();click(g,'explore-substation');const after=g.snapshot();
    assert.equal(after.ap,before.ap-1);assert.equal(after.inventory.cell,before.inventory.cell+1);assert.equal(after.inventory.scrap,before.inventory.scrap+2);assert.equal(after.hunger,Math.min(100,before.hunger+3));assert.equal(after.thirst,Math.min(100,before.thirst+4));assert.equal(after.noise,Math.min(10,before.noise+1));assert.equal(after.visits.substation,1);assert.ok(after.pending);
    if(after.injury>before.injury){injurySeen=true;assert.equal(after.hp,before.hp-8);}
    g.dispose();
  }assert.equal(injurySeen,true);
});

test('event decisions are mandatory, spend their advertised resources, and have different consequences',()=>{
  const seen=new Set();for(let seed=1;seed<=160;seed++){
    const g=start(seed),s=g.snapshot(),event=rules.events.find(e=>e.id===s.pending.id);seen.add(event.id);
    const blocked=g.root.querySelector('[data-action="explore-hardware"]');assert.equal(blocked.disabled,true);g.click(blocked);assert.deepEqual(g.snapshot(),s);
    const c=event.choices.find(c=>Object.entries(c.cost).every(([id,n])=>s.inventory[id]>=n));assert.ok(c);click(g,'choice-'+c.id);const after=g.snapshot();
    assert.equal(after.ap,s.ap);assert.equal(after.pending,null);assert.equal(after.history.length,1);assert.equal(after.history[0].id,event.id);assert.match(after.log[0],new RegExp(event.title));assert.notDeepEqual(after,s);g.dispose();
  }assert.equal(seen.size,14,'all fourteen distinct dilemmas are reachable through seeded gameplay');
});

test('crafting prerequisites, finite map supplies and radio date restrictions are enforced',()=>{
  const g=start(1);choices(g);click(g,'tab-shelter');let s=g.snapshot();assert.equal(g.root.querySelector('[data-action="project-radio"]').disabled,true);assert.equal(g.root.querySelector('[data-action="project-power"]').disabled,true);
  action(g,'explore','hardware');action(g,'explore','substation');
  s=g.snapshot();if(s.inventory.wire<2)action(g,'explore','hardware');
  if(g.snapshot().ap<1)action(g,'night');
  s=g.snapshot();action(g,'project','power');let after=g.snapshot();assert.equal(after.inventory.scrap,s.inventory.scrap-2);assert.equal(after.inventory.cell,s.inventory.cell-1);assert.equal(after.ap,s.ap-1);assert.equal(after.upgrades.power,true);
  action(g,'project','antenna');if(g.snapshot().ap<1)action(g,'night');if(g.snapshot().inventory.wire<1)action(g,'explore','hardware');if(g.snapshot().ap<1)action(g,'night');action(g,'project','radio');
  if(g.snapshot().ap<1)action(g,'night');s=g.snapshot();action(g,'transmit');after=g.snapshot();assert.equal(after.signal,s.signal+1);assert.equal(after.lastSignalDay,after.day);assert.equal(after.ap,s.ap-1);assert.equal(g.root.querySelector('[data-action="transmit"]').disabled,true);
  g.dispose();
  const finite=start(4);choices(finite);for(let n=0;n<3;n++)action(finite,'explore','market');assert.equal(finite.snapshot().visits.market,3);assert.equal(finite.root.querySelector('[data-action="explore-market"]').disabled,true);finite.dispose();
});

test('night accounting consumes one ration and water, lowers noise, advances the day and retains logs',()=>{
  const g=start(9);choices(g);let before=g.snapshot();click(g,'night');let after=g.snapshot();
  assert.equal(after.day,2);assert.equal(after.nights,1);assert.equal(after.ap,4);assert.equal(after.inventory.food,before.inventory.food-1);assert.equal(after.inventory.water,before.inventory.water-1);assert.equal(after.noise,Math.max(0,before.noise-3));assert.ok(after.log.some(x=>x.includes('夜间补给')));assert.ok(after.log.some(x=>x.includes('全城断电')));g.dispose();
});

test('ordinary play reaches an actual seven-night rescue across 32 deterministic seeds',()=>{
  const endings=new Set();for(let seed=1;seed<=32;seed++){
    const g=victory(seed),s=g.snapshot();assert.equal(g.phase,'finished','seed '+seed);assert.ok(['community','survivor'].includes(s.outcome),'seed '+seed+' ended '+s.outcome);assert.equal(s.day,7);assert.equal(s.nights,7);assert.equal(s.signal,3);assert.equal(s.upgrades.radio,true);assert.equal(rules.validSave(s),true);assert.match(g.root.textContent,/完成撤离/);endings.add(s.outcome);g.dispose();
  }assert.ok(endings.size>=1);
});

test('careless exploration without treatment can fail through real input and is not a cosmetic score loss',()=>{
  const g=start(1);let guard=0;while(g.phase==='playing'){
    assert.ok(guard++<70);choices(g,'careless');if(g.phase!=='playing')break;const s=g.snapshot();if(s.ap===0){click(g,'night');continue;}
    const target=rules.locations.find(l=>s.visits[l.id]<3);if(target){click(g,'tab-map');click(g,'explore-'+target.id);}else click(g,'salvage');
  }const s=g.snapshot();assert.ok(['death','collapse','lost'].includes(s.outcome));assert.ok(s.hp===0||s.sanity===0||s.nights===7);assert.equal(s.screen,'ended');assert.equal(rules.validSave(s),true);g.dispose();
});

test('pause blocks exploration, choices and night progression without advancing campaign RNG',()=>{
  const g=start(6),before=g.snapshot();g.pause();const choice=g.root.querySelector('.survival-choice');g.click(choice);g.tick(120);g.key('Enter',true);assert.deepEqual(g.snapshot(),before);g.resume();g.click(choice);choices(g);
  const played=g.snapshot();g.pause();g.click('[data-action="explore-market"]');g.click('[data-action="night"]');g.tick(60);assert.deepEqual(g.snapshot(),played);g.resume();g.dispose();
});

test('full saves restore pending events, inventory, map, RNG and identical future outcomes',()=>{
  let saved;const original=start(42,'normal',{onSave:value=>{saved=value;}});choices(original);action(original,'explore','hardware');click(original,'explore-substation');
  assert.ok(saved.pending);assert.equal(rules.validSave(saved),true);const resumed=createGame('blackout',{seed:999,savedState:saved});assert.deepEqual(resumed.snapshot(),original.snapshot());
  const a=victory(0,{game:original}),b=victory(0,{game:resumed});assert.deepEqual(b.snapshot(),a.snapshot());
  const ending=b.snapshot(),review=createGame('blackout',{savedState:ending});assert.equal(review.phase,'finished');assert.deepEqual(review.snapshot(),ending);assert.match(review.root.textContent,/事件记录/);assert.ok(JSON.stringify(ending).length<65536);a.dispose();b.dispose();review.dispose();
});

test('damaged campaign saves fall back safely and are cleared; hard mode has fewer starting supplies',()=>{
  for(const corrupted of [{version:999},null,{...rules.initial(1,'normal'),rng:-1},{...rules.initial(1,'normal'),pending:{id:'not-real',source:'bad'}},{...rules.initial(1,'normal'),inventory:{food:99}},{...rules.initial(1,'normal'),history:[{id:'child',choice:'fake',day:1}]}]){
    const saves=[];const g=createGame('blackout',{savedState:corrupted,onSave:value=>saves.push(value)});assert.equal(g.snapshot().screen,'setup');if(corrupted){assert.match(g.root.textContent,/损坏/);assert.deepEqual(saves,[null]);}g.dispose();
  }const g=start(1,'hard');assert.equal(g.snapshot().difficulty,'hard');assert.equal(g.snapshot().inventory.food,5);assert.equal(g.snapshot().inventory.water,5);g.dispose();
});

test('probability previews respond causally to injury, dusk, noise, guides and fortifications',()=>{
  const s=rules.initial(1,'normal'),location=rules.locations.find(l=>l.id==='substation');const initial=rules.exploreRisk(s,location);
  s.injury=2;assert.equal(rules.exploreRisk(s,location),initial+8);s.ap=1;assert.equal(rules.exploreRisk(s,location),initial+16);s.flags.guide=true;assert.equal(rules.exploreRisk(s,location),initial+8);
  s.noise=5;const danger=rules.nightRisk(s);s.upgrades.barricade=1;assert.equal(rules.nightRisk(s),danger-14);s.trust=3;assert.equal(rules.nightRisk(s),danger-20);
});


test('different choices and objectives produce distinct rescue and refuge endings through buttons',()=>{
  const lone=victory(10,{policy:'selfish'});assert.equal(lone.snapshot().outcome,'survivor');assert.equal(lone.snapshot().savedPeople,0);lone.dispose();
  const refuge=start(17);refuge.survivalPolicy='selfish';choices(refuge);action(refuge,'project','barricade');action(refuge,'explore','market');action(refuge,'explore','clinic');
  let guard=0;while(refuge.phase==='playing'){
    assert.ok(guard++<50);choices(refuge);if(refuge.phase!=='playing')break;const s=refuge.snapshot();
    if(s.ap===0)action(refuge,'night');else if(s.injury>0&&s.inventory.meds>0)action(refuge,'heal');else action(refuge,'rest');
  }assert.equal(refuge.snapshot().outcome,'refuge');assert.equal(refuge.snapshot().upgrades.radio,false);assert.match(refuge.root.textContent,/撤离未完成/);refuge.dispose();
});

test('repeatable bandages and built rainwater collection exchange resources without inventing supplies',()=>{
  const g=start(1);choices(g);let before=g.snapshot();action(g,'project','bandage');let after=g.snapshot();assert.equal(after.inventory.cloth,before.inventory.cloth-1);assert.equal(after.inventory.water,before.inventory.water-1);assert.equal(after.inventory.meds,before.inventory.meds+1);assert.equal(after.ap,before.ap-1);
  action(g,'explore','hardware');action(g,'project','filter');before=g.snapshot();action(g,'water');after=g.snapshot();assert.equal(after.inventory.water,before.inventory.water+2);assert.equal(after.ap,before.ap-1);assert.equal(after.upgrades.filter,true);g.dispose();
});
