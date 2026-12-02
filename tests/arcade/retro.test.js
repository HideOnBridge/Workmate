'use strict';
const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const { Arcade, createGame } = require('./harness');

const retroCatalog = JSON.parse(
  fs.readFileSync(path.join(__dirname, '../../Resources/Arcade/retro-catalog.json'), 'utf8')
);
const rules = Arcade.rules.retro;

test('retro catalog ships 5 childhood classic games with complete metadata', () => {
  assert.equal(retroCatalog.length, 5);
  assert.deepEqual(
    retroCatalog.map(g => g.id).sort(),
    ['battlecity', 'brawler', 'contra', 'island', 'plumber']
  );
  for (const g of retroCatalog) {
    assert.equal(g.category, '童年回忆');
    assert.ok(g.title && g.summary && g.instructions && g.icon && g.difficulty && g.duration);
  }
});

// ==================== 1. CONTRA ====================
test('contra rules: 8-way aim vector, prone posture, and 5-way spread shot', () => {
  const { aimVector, makePlayerBullets } = rules.contra;
  const upRight = aimVector(1, false, true, true, false, true);
  assert.ok(upRight.dx > 0.7 && upRight.dy < -0.7 && !upRight.prone);

  const prone = aimVector(1, false, false, false, true, true);
  assert.equal(prone.prone, true);
  assert.equal(prone.dx, 1);
  assert.equal(prone.dy, 0);

  const airDown = aimVector(1, false, false, false, true, false);
  assert.equal(airDown.prone, false);
  assert.equal(airDown.dy, 1);

  const spread = makePlayerBullets(100, 200, { dx: 1, dy: 0 }, 'S');
  assert.equal(spread.length, 5);
  assert.ok(spread.some(b => b.vy < -50) && spread.some(b => b.vy > 50));

  const laser = makePlayerBullets(100, 200, { dx: 1, dy: 0 }, 'L');
  assert.equal(laser.length, 1);
  assert.equal(laser[0].pierce, true);
  assert.equal(laser[0].damage, 2);
});

test('contra gameplay: move, jump, shoot, crouch, and Konami 30-life secret code', () => {
  const g = createGame('contra', { seed: 7 });
  const start = g.snapshot();
  assert.equal(start.player.lives, 3);
  assert.equal(start.player.weapon, 'N');

  // Enter Konami code ↑↑↓↓←→←→
  for (const key of rules.contra.KONAMI) {
    g.key(key, true);
    g.key(key, false);
  }
  g.tick(0.05);
  assert.equal(g.snapshot().player.lives, 30);
  assert.equal(g.snapshot().player.konamiUsed, true);

  // Move right and fire
  g.key('ArrowRight', true);
  g.key('j', true);
  g.tick(0.8);
  g.key('j', false);
  g.key('ArrowRight', false);
  const moved = g.snapshot();
  assert.ok(moved.player.x > start.player.x + 80);
  assert.ok(moved.bullets > 0 || moved.kills > 0);

  // Jump rises then lands
  g.key('k', true);
  g.tick(0.12);
  g.key('k', false);
  assert.equal(g.snapshot().player.onGround, false);
  g.tick(0.9);
  assert.equal(g.snapshot().player.onGround, true);

  // Crouch prone
  g.key('ArrowDown', true);
  g.tick(0.05);
  assert.equal(g.snapshot().player.prone, true);
  g.key('ArrowDown', false);

  g.dispose();
});

// ==================== 2. ADVENTURE ISLAND ====================
test('island rules: stamina drains continuously and skateboard absorbs one hit', () => {
  const { stepStamina, applyIslandHit } = rules.island;
  const afterRun = stepStamina(100, 5, true);
  const afterIdle = stepStamina(100, 5, false);
  assert.ok(afterRun < afterIdle && afterRun > 0);

  const rider = { lives: 3, skateboard: true, fairy: 0, invincible: 0 };
  const firstHit = applyIslandHit(rider);
  assert.equal(firstHit.brokeBoard, true);
  assert.equal(firstHit.lostLife, false);
  assert.equal(rider.skateboard, false);
  assert.equal(rider.lives, 3);

  rider.invincible = 0;
  const secondHit = applyIslandHit(rider);
  assert.equal(secondHit.lostLife, true);
  assert.equal(rider.lives, 2);
});

test('island gameplay: eating fruits restores stamina, cracking first egg grants stone axe', () => {
  const g = createGame('island', { seed: 11 });
  const init = g.snapshot();
  assert.equal(init.stage, 1);
  assert.equal(init.player.weapon, 'none');

  // Run right past first fruit (x=220) and first egg (x=310)
  g.key('ArrowRight', true);
  g.tick(1.5);
  g.key('ArrowRight', false);
  const s = g.snapshot();
  assert.ok(s.fruitsEaten >= 1, 'should eat fruit along path');
  assert.ok(s.eggsCracked >= 1, 'should crack first giant egg');
  assert.equal(s.player.weapon, 'axe');
  assert.ok(s.score >= 180);

  // Throw axe and jump
  g.key('j', true);
  g.tick(0.05);
  g.key('j', false);
  g.key(' ', true);
  g.tick(0.15);
  g.key(' ', false);
  assert.ok(g.snapshot().player.y < 296);

  g.dispose();
});

// ==================== 3. KUNIO BRAWLER ====================
test('brawler rules: 2.5D depth check and escalating 3-hit combo damage', () => {
  const { canStrike25D, nextComboDamage } = rules.brawler;
  const hero = { x: 200, z: 300, y: 0, facing: 1 };
  assert.equal(canStrike25D(hero, { x: 245, z: 315, y: 0 }, 56, 28), true);
  assert.equal(canStrike25D(hero, { x: 245, z: 360, y: 0 }, 56, 28), false, 'too far in Z depth');
  assert.equal(canStrike25D(hero, { x: 140, z: 300, y: 0 }, 56, 28), false, 'behind attacker');

  assert.ok(nextComboDamage(2, false) > nextComboDamage(1, false));
  assert.ok(nextComboDamage(0, true) > nextComboDamage(0, false));
});

test('brawler gameplay: 2.5D movement, punch/kick/super move, and enemy damage', () => {
  const g = createGame('brawler', { seed: 3 });
  const init = g.snapshot();
  assert.equal(init.zone, 1);
  assert.equal(init.aliveEnemies, 3);
  assert.equal(init.player.sp, 50);

  // Move up in Z depth and right toward enemies
  g.key('ArrowUp', true);
  g.key('ArrowRight', true);
  g.tick(0.5);
  g.key('ArrowUp', false);
  g.key('ArrowRight', false);
  const moved = g.snapshot();
  assert.ok(moved.player.z < init.player.z);
  assert.ok(moved.player.x > init.player.x);

  // Trigger super hurricane spin (costs 40 SP from 50 -> 10)
  g.key('l', true);
  g.tick(0.06);
  g.key('l', false);
  const afterSuper = g.snapshot();
  assert.equal(afterSuper.player.attackType, 'super');
  assert.ok(afterSuper.player.sp <= 15);

  // Wait for super animation end, then walk to enemies and punch
  g.tick(0.5);
  g.key('ArrowRight', true);
  g.tick(1.0);
  g.key('ArrowRight', false);
  for (let i = 0; i < 6; i++) {
    g.key('j', true);
    g.tick(0.06);
    g.key('j', false);
    g.tick(0.22);
  }
  assert.ok(g.snapshot().score > 0 || g.snapshot().aliveEnemies < 3);

  g.dispose();
});

// ==================== 4. BATTLE CITY ====================
test('battlecity rules: brick destruction, steel piercing only at Lv3, river blocking, eagle protection', () => {
  const { makeStageGrid, tankBlocked, resolveShellTileHit, fortifyEagle, TILE } = rules.battlecity;
  const grid = makeStageGrid(0);

  // Brick at (2, 3) is destroyed by Lv1 shell
  assert.equal(grid[3][2], 1);
  const brickHit = resolveShellTileHit(grid, 2 * TILE + 5, 3 * TILE + 5, 1, true);
  assert.equal(brickHit.stop, true);
  assert.equal(brickHit.destroyed, 1);
  assert.equal(grid[3][2], 0);

  // Steel at (11, 11) blocks Lv1, destroyed by Lv3
  assert.equal(grid[11][11], 2);
  const lv1Steel = resolveShellTileHit(grid, 11 * TILE + 5, 11 * TILE + 5, 1, true);
  assert.equal(lv1Steel.destroyed, 0);
  assert.equal(grid[11][11], 2);

  const lv3Steel = resolveShellTileHit(grid, 11 * TILE + 5, 11 * TILE + 5, 3, true);
  assert.equal(lv3Steel.destroyed, 1);
  assert.equal(grid[11][11], 0);

  // Friendly shell doesn't destroy own eagle, enemy shell destroys it
  assert.equal(resolveShellTileHit(grid, 12 * TILE + 4, 24 * TILE + 4, 3, true).eagleHit, false);
  assert.equal(resolveShellTileHit(grid, 12 * TILE + 4, 24 * TILE + 4, 1, false).eagleHit, true);

  // Shovel fortifies eagle walls to steel (2)
  fortifyEagle(grid, 2);
  assert.equal(grid[23][12], 2);

  // Water blocks tank in Stage 2
  const stage2 = makeStageGrid(1);
  assert.equal(tankBlocked(stage2, 3 * TILE, 8 * TILE), true);
});

test('battlecity gameplay: tank moves, fires shells, and spawns enemies cleanly', () => {
  const g = createGame('battlecity', { seed: 5 });
  const init = g.snapshot();
  assert.equal(init.stage, 1);
  assert.equal(init.eagleAlive, true);
  assert.equal(init.player.level, 1);

  // Drive up and fire
  g.key('ArrowUp', true);
  g.tick(0.6);
  g.key('ArrowUp', false);
  assert.ok(g.snapshot().player.y < init.player.y);

  g.key(' ', true);
  g.tick(0.1);
  g.key(' ', false);
  g.tick(1.0);
  assert.ok(g.snapshot().activeEnemies >= 1);

  g.dispose();
});

// ==================== 5. PLUMBER ====================
test('plumber rules: form upgrades, damage downgrade protection, and flagpole height bonus', () => {
  const { resolvePowerChange, resolveHeroDamage, flagpoleBonus } = rules.plumber;
  assert.equal(resolvePowerChange('small', 'mushroom'), 'big');
  assert.equal(resolvePowerChange('big', 'flower'), 'fire');

  const d1 = resolveHeroDamage('fire');
  assert.equal(d1.nextForm, 'big');
  assert.equal(d1.lostLife, false);

  const d2 = resolveHeroDamage('big');
  assert.equal(d2.nextForm, 'small');
  assert.equal(d2.lostLife, false);

  const d3 = resolveHeroDamage('small');
  assert.equal(d3.lostLife, true);

  assert.ok(flagpoleBonus(130, 120, 356) > flagpoleBonus(340, 120, 356));
});

test('plumber gameplay: collects coins, bumps ? block for mushroom, and jumps safely', () => {
  const g = createGame('plumber', { seed: 9 });
  const init = g.snapshot();
  assert.equal(init.stage, 1);
  assert.equal(init.hero.form, 'small');

  // Run right to collect first coins at x=165, 197
  g.key('ArrowRight', true);
  g.tick(0.95);
  g.key('ArrowRight', false);
  const afterRun = g.snapshot();
  assert.ok(afterRun.coins >= 1, 'should collect coins on path');
  assert.ok(afterRun.score >= 50);

  // Jump under ? block at x=224
  g.key(' ', true);
  g.tick(0.28);
  g.key(' ', false);
  g.tick(0.5);
  assert.ok(g.snapshot().hero.onGround);

  g.dispose();
});

test('all 5 retro games support SFX toggle button and freeze cleanly on pause', () => {
  for (const id of ['contra', 'island', 'brawler', 'battlecity', 'plumber']) {
    const g = createGame(id, { seed: 42 });
    const sfx = g.root.querySelector('[data-action="toggle-sfx"]');
    assert.ok(sfx, id + ' missing sfx button');
    sfx.click();
    assert.ok(sfx.textContent.includes('静音'));
    sfx.click();
    assert.ok(sfx.textContent.includes('音效'));

    g.tick(0.4);
    g.pause();
    const snap = JSON.stringify(g.snapshot());
    g.tick(5);
    g.key('ArrowRight', true);
    g.key('j', true);
    g.key(' ', true);
    assert.equal(JSON.stringify(g.snapshot()), snap, id + ' mutated while paused');
    g.dispose();
  }
});
