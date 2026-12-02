'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const {Arcade, createGame} = require('./harness');
const folder = path.join(__dirname, '../../Resources/Arcade');
const catalog = ['retro','puzzle','arcade','brain','mystery','survival','stealth'].flatMap(family => JSON.parse(fs.readFileSync(path.join(folder, family+'-catalog.json'),'utf8')));
test('60 unique shipped web games have matching factories, Chinese metadata and full local resources', () => {
  assert.equal(catalog.length, 60); assert.equal(new Set(catalog.map(g=>g.id)).size,60);
  assert.deepEqual([...Arcade.ids()].sort(),catalog.map(g=>g.id).sort());
  for (const g of catalog) {
    assert.match(g.id,/^[a-z0-9-]+$/);
    for (const key of ['title','summary','instructions','icon']) assert.ok(g[key]?.trim(),g.id+' '+key);
    assert.ok(['童年回忆','益智棋盘','街机动作','脑力与纸牌','悬疑与生存'].includes(g.category));
    if(g.category==='悬疑与生存')for(const key of ['duration','difficulty','contentNote'])assert.ok(g[key]?.trim(),g.id+' '+key);
    if(g.category==='童年回忆')for(const key of ['duration','difficulty'])assert.ok(g[key]?.trim(),g.id+' '+key);
  }
  const html = fs.readFileSync(path.join(folder,'index.html'),'utf8');
  for (const [,src] of html.matchAll(/(?:src|href)="([^"]+)"/g)) {
    assert.ok(!src.includes('://')); assert.ok(fs.existsSync(path.join(folder,src)),src);
  }
  assert.ok(html.includes("connect-src 'none'"));
});
for (const entry of catalog) {
  test(entry.id+': reproducible initialization, input freeze and cleanup', () => {
    const a=createGame(entry.id,{seed:77}), b=createGame(entry.id,{seed:77});
    assert.equal(JSON.stringify(a.snapshot()),JSON.stringify(b.snapshot()));
    a.tick(.3); a.key('ArrowRight',true); a.key('ArrowRight',false); a.pause();
    const frozen=JSON.stringify(a.snapshot()); a.tick(10); a.key('x',true);
    for(const button of a.root.querySelectorAll('button')) a.click(button);
    assert.equal(JSON.stringify(a.snapshot()),frozen); assert.equal(a.api.keys.size,0);
    a.resume(); a.tick(.05); assert.ok(Number.isFinite(a.score)); a.dispose(); b.dispose();
    assert.equal(a.root.children.length,0);
  });
  test(entry.id+': sustained normal inputs keep state finite across seeds', () => {
    function finite(value) {
      if(typeof value==='number') assert.ok(Number.isFinite(value), entry.id+' non-finite state');
      else if(value&&typeof value==='object') Object.values(value).forEach(finite);
    }
    for(const seed of [1,17,439]) {
      const g=createGame(entry.id,{seed});
      const keys=['ArrowRight','ArrowUp',' ','ArrowLeft','ArrowDown','Enter'];
      for(let i=0;i<90&&g.phase==='playing';i++) {
        const key=keys[i%keys.length];g.key(key,true,{preventDefault(){}});g.tick(.12);g.key(key,false);
        if(i%6===0) {
          const buttons=g.root.querySelectorAll('button:not(:disabled)');
          if(buttons.length)g.click(buttons[(i+seed)%buttons.length]);
        }
        finite(g.instance.getState());assert.ok(Number.isFinite(g.score));
      }
      g.dispose();
    }
  });
}
