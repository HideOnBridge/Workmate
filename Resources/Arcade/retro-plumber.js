(function (global) {
  'use strict';
  const { W, H, clamp, overlap, drawSprite, drawScanlines, drawBar, createScreen } = global.RetroCore;

  const GRAVITY = 1320;
  const TILE = 32;

  function resolvePowerChange(currentForm, pickup) {
    if (pickup === 'mushroom') return currentForm === 'small' ? 'big' : currentForm;
    if (pickup === 'flower') return 'fire';
    return currentForm;
  }

  function resolveHeroDamage(currentForm) {
    if (currentForm === 'fire') return { nextForm: 'big', lostLife: false };
    if (currentForm === 'big') return { nextForm: 'small', lostLife: false };
    return { nextForm: 'small', lostLife: true };
  }

  function flagpoleBonus(heroY, poleTopY, poleBottomY) {
    const ratio = clamp((poleBottomY - heroY) / Math.max(1, poleBottomY - poleTopY), 0, 1);
    return 100 + Math.round(ratio * 9) * 100;
  }

  function buildPlumberStages() {
    return [
      {
        name: 'WORLD 1-1 · 阳光草坪',
        theme: 'overworld',
        length: 2560,
        platforms: [
          { x: 0, y: 356, w: 880, h: 64 },
          { x: 960, y: 356, w: 620, h: 64 },
          { x: 1660, y: 356, w: 900, h: 64 },
          { x: 460, y: 300, w: 54, h: 56, pipe: true },
          { x: 760, y: 282, w: 54, h: 74, pipe: true },
          { x: 1380, y: 292, w: 54, h: 64, pipe: true },
          { x: 2040, y: 324, w: 32, h: 32, stair: true },
          { x: 2072, y: 292, w: 32, h: 64, stair: true },
          { x: 2104, y: 260, w: 32, h: 96, stair: true },
          { x: 2136, y: 228, w: 64, h: 128, stair: true }
        ],
        blocks: [
          { x: 224, y: 252, kind: 'q', reward: 'mushroom' },
          { x: 288, y: 252, kind: 'brick' },
          { x: 320, y: 252, kind: 'q', reward: 'coin' },
          { x: 352, y: 252, kind: 'brick' },
          { x: 384, y: 252, kind: 'q', reward: 'flower' },
          { x: 610, y: 252, kind: 'q', reward: 'coin' },
          { x: 642, y: 252, kind: 'brick' },
          { x: 1080, y: 252, kind: 'brick' },
          { x: 1112, y: 252, kind: 'q', reward: 'flower' },
          { x: 1144, y: 252, kind: 'brick' },
          { x: 1750, y: 248, kind: 'q', reward: 'coin' },
          { x: 1782, y: 248, kind: 'q', reward: 'coin' },
          { x: 1814, y: 248, kind: 'brick' }
        ],
        coins: [
          { x: 165, y: 312 }, { x: 197, y: 312 }, { x: 525, y: 242 }, { x: 557, y: 242 },
          { x: 904, y: 266 }, { x: 936, y: 266 }, { x: 1260, y: 312 }, { x: 1292, y: 312 },
          { x: 1605, y: 266 }, { x: 1637, y: 266 }, { x: 1910, y: 312 }, { x: 1942, y: 312 }
        ],
        enemies: [
          { x: 360, y: 328, kind: 'goomba', minX: 160, maxX: 450 },
          { x: 620, y: 328, kind: 'goomba', minX: 520, maxX: 750 },
          { x: 1100, y: 322, kind: 'turtle', minX: 970, maxX: 1365 },
          { x: 1260, y: 328, kind: 'goomba', minX: 980, maxX: 1365 },
          { x: 1760, y: 322, kind: 'turtle', minX: 1670, maxX: 2020 },
          { x: 1900, y: 328, kind: 'goomba', minX: 1670, maxX: 2020 }
        ],
        flagX: 2340, boss: null, axe: null
      },
      {
        name: 'WORLD 1-4 · 熔岩城堡',
        theme: 'castle',
        length: 2320,
        platforms: [
          { x: 0, y: 356, w: 580, h: 64 },
          { x: 660, y: 332, w: 260, h: 88 },
          { x: 1000, y: 356, w: 540, h: 64 },
          { x: 1180, y: 260, w: 150, h: 20 },
          { x: 1620, y: 324, w: 460, h: 22, bridge: true },
          { x: 2080, y: 324, w: 240, h: 96 }
        ],
        blocks: [
          { x: 210, y: 252, kind: 'q', reward: 'mushroom' },
          { x: 242, y: 252, kind: 'q', reward: 'flower' },
          { x: 760, y: 228, kind: 'q', reward: 'coin' },
          { x: 1100, y: 252, kind: 'q', reward: 'flower' },
          { x: 1420, y: 252, kind: 'brick' },
          { x: 1452, y: 252, kind: 'q', reward: 'coin' }
        ],
        coins: [
          { x: 350, y: 310 }, { x: 382, y: 310 }, { x: 610, y: 266 },
          { x: 950, y: 266 }, { x: 1220, y: 218 }, { x: 1252, y: 218 }
        ],
        enemies: [
          { x: 420, y: 328, kind: 'goomba', minX: 240, maxX: 560 },
          { x: 820, y: 298, kind: 'turtle', minX: 670, maxX: 900 },
          { x: 1320, y: 328, kind: 'goomba', minX: 1020, maxX: 1520 }
        ],
        flagX: null,
        boss: { x: 1910, y: 264, w: 56, h: 60, hp: 8, maxHp: 8, dir: -1, cd: 1.5, hopCd: 1.9, vy: 0, flash: 0 },
        axe: { x: 2120, y: 286, w: 26, h: 34 }
      }
    ];
  }

  // ==================== HIGH-DETAIL 14x16 PIXEL HERO & MONSTERS ====================
  const PAL_RED = { O: '#141720', R: '#e63946', K: '#5c3a21', S: '#ffcb9a', B: '#2563eb', Y: '#ffd659', W: '#ffffff' };
  const PAL_FIRE = { O: '#141720', R: '#ffffff', K: '#c92a2a', S: '#ffcb9a', B: '#e63946', Y: '#ffd659', W: '#ffe066' };

  const HERO_STAND = [
    '....OOOOOO....',
    '...ORRRRRRO...',
    '..ORRRRRRRRRO.',
    '..OKKKSSKSO...',
    '.OKSKSSSKSSO..',
    '.OKSKSSSKKKO..',
    '..OKKSSSSSO...',
    '...OORRRRO....',
    '..ORRBBRRRO...',
    '.ORRBBBBBRRO..',
    '.OSSBYBYBSSO..',
    '..OOBBBBBBO...',
    '...OBBOOBBO...',
    '..OKKKOOKKKO..',
    '..OOOOOOOOOO..',
    '..............'
  ];
  const HERO_RUN = [
    '....OOOOOO....',
    '...ORRRRRRO...',
    '..ORRRRRRRRRO.',
    '..OKKKSSKSO...',
    '.OKSKSSSKSSO..',
    '.OKSKSSSKKKO..',
    '..OKKSSSSSO...',
    '..OORRRRRRO...',
    '.ORRBBBBBRRO..',
    '.OSSBYBYBSSO..',
    '..OOBBBBBBO...',
    '..OBBO..OBBO..',
    '.OKKKO...OKKKO',
    '.OOOOO...OOOOO',
    '..............',
    '..............'
  ];
  const HERO_JUMP = [
    '....OOOOOO.OO.',
    '...ORRRRRROSSO',
    '..ORRRRRRRROSO',
    '..OKKKSSKSORO.',
    '.OKSKSSSKSSRO.',
    '.OKSKSSSKKKO..',
    '..OKKSSSSSO...',
    '..OORRBBRRO...',
    '.OSSBYBYBBO...',
    '..OOBBBBBBO...',
    '..OBBO..OBBO..',
    '.OKKKO...OKKKO',
    '.OOOOO...OOOOO',
    '..............',
    '..............',
    '..............'
  ];

  const GOOMBA_SPRITE = [
    '....OOOOOO....',
    '...OMMMMMMO...',
    '..OMMMMMMMMO..',
    '.OMMOOMMOOMMO.',
    '.OMMOWMMWOMMO.',
    'OMMMOWMMWOMMMO',
    'OMMMMMMMMMMMMO',
    '.OOSSSSSSSSOO.',
    '...OSSSSSSO...',
    '..OKKKOOKKKO..',
    '..OOOOOOOOOO..',
    '..............'
  ];
  const GOOMBA_PAL = { O: '#181414', M: '#9c4e24', S: '#f7d2a8', W: '#ffffff', K: '#3b2416' };

  global.Arcade.rules.retro.plumber = { resolvePowerChange, resolveHeroDamage, flagpoleBonus, buildPlumberStages };

  global.Arcade.register('plumber', api => {
    const s = createScreen(api, {
      bgm: 'plumber',
      buttons: [
        { label: '←', key: 'ArrowLeft', action: 'left' },
        { label: '→', key: 'ArrowRight', action: 'right' },
        { label: '火球 · J', key: 'j', kind: 'action', action: 'fire' },
        { label: '跳跃 · 空格', key: ' ', kind: 'special', action: 'jump' }
      ],
      hint: '←/→ 或 A/D 奔跑（Shift 加速）· 空格/W/K 跳跃 · J/Z 扔火球 · 顶「?」砖升级，踩龟壳清场！'
    });

    const stages = buildPlumberStages();
    let stageIndex = 0;
    let score = 0;
    let coinsCollected = 0;
    let cameraX = 0;
    let cur = null;
    let pickups = [];
    let fireballs = [];
    let bossFlames = [];
    let bridgeCollapsed = false;

    const hero = {
      x: 56, y: 326, w: 26, h: 30, vx: 0, vy: 0, facing: 1,
      onGround: true, form: 'small', lives: 3, invincible: 0.8, fireCd: 0, anim: 0
    };

    function syncSize() {
      const targetH = hero.form === 'small' ? 30 : 42;
      if (hero.h !== targetH) {
        hero.y -= (targetH - hero.h);
        hero.h = targetH;
      }
    }

    function loadStage(idx) {
      stageIndex = idx;
      const tpl = stages[idx];
      cur = {
        ...tpl,
        platforms: tpl.platforms.map(p => ({ ...p, alive: true })),
        blocks: tpl.blocks.map(b => ({ ...b, w: TILE, h: TILE, used: false, broken: false, bump: 0 })),
        coins: tpl.coins.map(c => ({ ...c, taken: false })),
        enemies: tpl.enemies.map(e => ({
          ...e, w: 28, h: e.kind === 'turtle' ? 32 : 24,
          vx: -62, vy: 0, alive: true, shell: false, sliding: false
        })),
        boss: tpl.boss ? { ...tpl.boss, alive: true } : null,
        axe: tpl.axe ? { ...tpl.axe, triggered: false } : null
      };
      pickups = []; fireballs = []; bossFlames = []; bridgeCollapsed = false;
      hero.x = 56; hero.y = 356 - hero.h; hero.vx = 0; hero.vy = 0; hero.onGround = true; hero.invincible = 1.0;
      cameraX = 0;
      s.banner.show(cur.name, cur.boss ? '用火球击败霸王龟，或跳过它斩断吊桥巨斧！' : '顶开问号砖吃蘑菇与火焰花，冲向终点旗杆！', 2.0, cur.boss ? '#ff6e59' : '#ffe066');
    }

    loadStage(0);

    function shootFireball() {
      if (hero.form !== 'fire' || hero.fireCd > 0 || fireballs.length >= 2) return;
      fireballs.push({ x: hero.x + (hero.facing > 0 ? hero.w : -4), y: hero.y + 14, vx: hero.facing * 350, vy: 80, life: 2.2 });
      hero.fireCd = 0.28;
      s.audio.play('shoot');
    }

    function tryJump() {
      if (!hero.onGround) return;
      hero.vy = -545;
      hero.onGround = false;
      s.audio.play('jump');
    }

    function damageHero(instantFall = false) {
      if (!instantFall && hero.invincible > 0) return;
      const res = instantFall ? { nextForm: 'small', lostLife: true } : resolveHeroDamage(hero.form);
      hero.form = res.nextForm; syncSize();
      s.audio.play('hurt'); s.shake.trigger(6, 0.2);
      if (!res.lostLife) {
        hero.invincible = 1.8;
        s.particles.text(hero.x + 12, hero.y - 10, '缩小保护!', '#ffd659');
        return;
      }
      hero.lives--;
      if (hero.lives <= 0) { api.end('管道冒险受挫！记住蘑菇砖位置再来挑战。', score); return; }
      hero.x = Math.max(56, cameraX + 48);
      const safe = cur.platforms.find(p => p.alive && !p.pipe && !p.stair && p.x + p.w > hero.x && p.x <= hero.x + 40) || cur.platforms[0];
      hero.x = clamp(hero.x, safe.x + 12, safe.x + safe.w - 36);
      hero.y = safe.y - hero.h - 24;
      hero.vx = 0; hero.vy = 0; hero.invincible = 2.0;
    }

    function hitBlockFromBelow(b) {
      b.bump = 0.14;
      if (b.kind === 'brick') {
        if (hero.form !== 'small') {
          b.broken = true; score += 50; api.score(score); s.audio.play('hit');
          s.particles.burst(api, b.x + 16, b.y + 16, 10, ['#c96a42', '#e8a27a'], 170);
        } else s.audio.play('hit');
        return;
      }
      if (b.kind === 'q' && !b.used) {
        b.used = true;
        if (b.reward === 'coin') {
          coinsCollected++; score += 100; api.score(score); s.audio.play('coin');
          s.particles.text(b.x + 16, b.y - 8, '+100', '#ffe066');
        } else {
          const kind = (b.reward === 'flower' && hero.form === 'small') ? 'mushroom' : b.reward;
          pickups.push({ x: b.x + 4, y: b.y - 26, w: 24, h: 24, vx: kind === 'mushroom' ? 88 : 0, vy: 0, kind });
          s.audio.play('pickup');
        }
      }
    }

    s.onPress(key => {
      if (key === ' ' || key === 'ArrowUp' || key === 'w' || key === 'k') tryJump();
      if (key === 'j' || key === 'z') shootFireball();
    });

    s.frame((dt, elapsed) => {
      hero.fireCd = Math.max(0, hero.fireCd - dt);
      hero.invincible = Math.max(0, hero.invincible - dt);

      const left = s.held('ArrowLeft', 'a');
      const right = s.held('ArrowRight', 'd');
      const move = (right ? 1 : 0) - (left ? 1 : 0);
      const maxSpd = s.held('Shift') ? 275 : 215;

      if (move !== 0) {
        hero.facing = move;
        hero.vx = clamp(hero.vx + move * 1250 * dt, -maxSpd, maxSpd);
        if (hero.onGround) hero.anim += dt * 11;
      } else {
        hero.vx *= Math.pow(0.8, dt * 60);
        if (Math.abs(hero.vx) < 8) hero.vx = 0;
      }
      if (!s.held(' ', 'ArrowUp', 'w', 'k') && hero.vy < -230) hero.vy += GRAVITY * 0.85 * dt;

      const solids = [...cur.platforms.filter(p => p.alive), ...cur.blocks.filter(b => !b.broken)];

      hero.x = clamp(hero.x + hero.vx * dt, 8, cur.length - hero.w - 8);
      for (const box of solids) {
        if (overlap(hero, box)) {
          if (hero.vx > 0) hero.x = box.x - hero.w;
          else if (hero.vx < 0) hero.x = box.x + box.w;
          hero.vx = 0;
        }
      }

      hero.vy = Math.min(720, hero.vy + GRAVITY * dt);
      hero.y += hero.vy * dt;
      hero.onGround = false;
      for (const box of solids) {
        if (overlap(hero, box)) {
          if (hero.vy > 0) { hero.y = box.y - hero.h; hero.vy = 0; hero.onGround = true; }
          else if (hero.vy < 0) {
            hero.y = box.y + box.h; hero.vy = 0;
            if (box.kind === 'q' || box.kind === 'brick') hitBlockFromBelow(box);
          }
        }
      }

      for (const b of cur.blocks) b.bump = Math.max(0, b.bump - dt);
      if (hero.y > H + 20) { damageHero(true); if (hero.lives <= 0) return; }
      cameraX = clamp(hero.x - W * 0.35, 0, Math.max(0, cur.length - W));

      for (const c of cur.coins) {
        if (!c.taken && overlap(hero, { x: c.x, y: c.y, w: 20, h: 24 })) {
          c.taken = true; coinsCollected++; score += 50; api.score(score); s.audio.play('coin');
          s.particles.text(c.x + 10, c.y - 6, '+50', '#ffe066');
        }
      }

      for (let i = pickups.length - 1; i >= 0; i--) {
        const pk = pickups[i];
        if (pk.vx !== 0) {
          pk.vy = Math.min(540, pk.vy + GRAVITY * dt);
          pk.x += pk.vx * dt;
          for (const box of solids) if (overlap(pk, box)) { pk.vx *= -1; pk.x += pk.vx * dt; break; }
          pk.y += pk.vy * dt;
          for (const box of solids) if (overlap(pk, box) && pk.vy >= 0) { pk.y = box.y - pk.h; pk.vy = 0; }
        }
        if (overlap(hero, pk)) {
          hero.form = resolvePowerChange(hero.form, pk.kind); syncSize();
          score += 200; api.score(score); s.audio.play('powerup');
          s.particles.text(hero.x + 12, hero.y - 12, pk.kind === 'flower' ? '火焰花!' : '变大蘑菇!', '#7ef7a5', 1.0);
          pickups.splice(i, 1);
        } else if (pk.y > H + 30) pickups.splice(i, 1);
      }

      for (let i = fireballs.length - 1; i >= 0; i--) {
        const fb = fireballs[i];
        fb.life -= dt; fb.vy = Math.min(560, fb.vy + 1150 * dt);
        fb.x += fb.vx * dt; fb.y += fb.vy * dt;
        if (fb.life <= 0 || fb.y > H + 20) { fireballs.splice(i, 1); continue; }
        const fBox = { x: fb.x - 5, y: fb.y - 5, w: 10, h: 10 };
        let consumed = false;
        for (const box of solids) {
          if (overlap(fBox, box)) {
            if (fb.vy > 0 && fb.y - 5 < box.y + 8) { fb.y = box.y - 6; fb.vy = -270; }
            else { consumed = true; break; }
          }
        }
        if (consumed) { fireballs.splice(i, 1); continue; }
        for (const e of cur.enemies) {
          if (e.alive && overlap(fBox, e)) {
            e.alive = false; score += 150; api.score(score); s.audio.play('explosion');
            s.particles.burst(api, e.x + 14, e.y + 12, 10, ['#ff6b6b', '#ffe066'], 150);
            consumed = true; break;
          }
        }
        if (!consumed && cur.boss && cur.boss.alive && overlap(fBox, cur.boss)) {
          cur.boss.hp--; cur.boss.flash = 0.12; consumed = true;
          s.audio.play(cur.boss.hp <= 0 ? 'clear' : 'hit');
          if (cur.boss.hp <= 0) {
            cur.boss.alive = false; score += 1000; api.score(score); s.shake.trigger(10, 0.45);
            s.particles.burst(api, cur.boss.x + 28, cur.boss.y + 30, 32, ['#ff5722', '#ffe066', '#ffffff'], 230);
            api.end('火焰击败熔岩霸王龟！蘑菇王国恢复和平！', score); return;
          }
        }
        if (consumed) fireballs.splice(i, 1);
      }

      for (const e of cur.enemies) {
        if (!e.alive) continue;
        if (e.sliding) {
          e.x += e.vx * dt;
          if (e.x < e.minX - 180 || e.x > e.maxX + 320) { e.alive = false; continue; }
          for (const other of cur.enemies) {
            if (other !== e && other.alive && overlap(e, other)) {
              other.alive = false; score += 200; api.score(score); s.audio.play('stomp');
              s.particles.text(other.x + 12, other.y - 6, '龟壳连杀 +200!', '#70f3ff');
            }
          }
        } else if (!e.shell) {
          e.x += e.vx * dt;
          if (e.x < e.minX) { e.x = e.minX; e.vx = Math.abs(e.vx); }
          if (e.x > e.maxX) { e.x = e.maxX; e.vx = -Math.abs(e.vx); }
        }

        if (overlap(hero, e)) {
          const stomping = hero.vy > 0 && (hero.y + hero.h - hero.vy * dt) <= e.y + 14;
          if (e.shell && !e.sliding) {
            e.sliding = true; e.vx = (hero.x < e.x ? 1 : -1) * 340; e.x += (e.vx > 0 ? 12 : -12);
            s.audio.play('stomp'); s.particles.text(e.x + 12, e.y - 8, '踢飞龟壳!', '#ffe066');
          } else if (stomping) {
            hero.vy = -340; s.audio.play('stomp');
            if (e.kind === 'turtle' && !e.shell) {
              e.shell = true; e.h = 20; e.y += 12; e.vx = 0; score += 100; api.score(score);
              s.particles.text(e.x + 12, e.y - 6, '+100', '#ffe066');
            } else {
              e.alive = false; score += 120; api.score(score);
              s.particles.burst(api, e.x + 14, e.y + 12, 8, ['#d9a066', '#ffe066'], 120);
              s.particles.text(e.x + 12, e.y - 6, '+120', '#ffe066');
            }
          } else { damageHero(false); if (hero.lives <= 0) return; }
        }
      }

      if (cur.flagX && hero.x + hero.w >= cur.flagX) {
        score += flagpoleBonus(hero.y, 120, 356); api.score(score); s.audio.play('clear');
        loadStage(1); return;
      }

      if (cur.boss && cur.boss.alive) {
        cur.boss.flash = Math.max(0, cur.boss.flash - dt);
        cur.boss.x += cur.boss.dir * 52 * dt;
        if (cur.boss.x < 1760) cur.boss.dir = 1;
        if (cur.boss.x > 1990) cur.boss.dir = -1;
        cur.boss.hopCd -= dt;
        if (cur.boss.hopCd <= 0 && cur.boss.y >= 264) { cur.boss.vy = -360; cur.boss.hopCd = 2.0; }
        cur.boss.vy += 900 * dt; cur.boss.y = Math.min(264, cur.boss.y + cur.boss.vy * dt);
        if (cur.boss.y >= 264) cur.boss.vy = 0;
        if (hero.x > 1420) {
          cur.boss.cd -= dt;
          if (cur.boss.cd <= 0) { cur.boss.cd = 1.65; bossFlames.push({ x: cur.boss.x - 6, y: cur.boss.y + 22, vx: -225 }); s.audio.play('boss'); }
        }
        if (overlap(hero, cur.boss)) { damageHero(false); if (hero.lives <= 0) return; }
      }
      for (let i = bossFlames.length - 1; i >= 0; i--) {
        const bf = bossFlames[i]; bf.x += bf.vx * dt;
        if (bf.x < cameraX - 30) { bossFlames.splice(i, 1); continue; }
        if (overlap(hero, { x: bf.x - 10, y: bf.y - 6, w: 20, h: 12 })) {
          bossFlames.splice(i, 1); damageHero(false); if (hero.lives <= 0) return;
        }
      }
      if (cur.axe && !cur.axe.triggered && overlap(hero, cur.axe)) {
        cur.axe.triggered = true; bridgeCollapsed = true;
        for (const p of cur.platforms) if (p.bridge) p.alive = false;
        if (cur.boss) cur.boss.alive = false;
        score += 1000; api.score(score); s.audio.play('clear'); s.shake.trigger(10, 0.45);
        api.end('斩断吊桥巨斧，霸王龟坠入熔岩！蘑菇王国胜利通关！', score); return;
      }

      // Render
      const ctx = s.ctx;
      const sh = s.shake.offset(elapsed);
      ctx.save();
      ctx.translate(sh.x, sh.y);

      if (cur.theme === 'overworld') {
        const sky = ctx.createLinearGradient(0, 0, 0, H);
        sky.addColorStop(0, '#4ca6ff'); sky.addColorStop(1, '#9cd9ff');
        ctx.fillStyle = sky; ctx.fillRect(0, 0, W, H);
        ctx.fillStyle = '#ffffff';
        for (let i = 0; i < 8; i++) {
          const cx = Math.round(i * 230 - (cameraX * 0.25) % 230);
          ctx.fillRect(cx, 54 + (i % 2) * 32, 64, 18); ctx.fillRect(cx + 14, 42 + (i % 2) * 32, 36, 14);
        }
        ctx.fillStyle = '#38a169';
        for (let i = 0; i < 6; i++) {
          const hx = Math.round(i * 320 - (cameraX * 0.45) % 320);
          ctx.beginPath(); ctx.arc(hx + 80, 360, 76, Math.PI, 0); ctx.fill();
        }
      } else {
        ctx.fillStyle = '#18131d'; ctx.fillRect(0, 0, W, H);
        ctx.fillStyle = '#2a2233';
        for (let i = 0; i < 10; i++) ctx.fillRect(Math.round(i * 180 - (cameraX * 0.4) % 180) + 40, 80, 70, 280);
        ctx.fillStyle = '#d9381e'; ctx.fillRect(0, 386, W, 34);
        ctx.fillStyle = '#ff9f1c';
        for (let x = -((elapsed * 42) % 36); x < W; x += 36) ctx.fillRect(Math.round(x), 388, 18, 5);
      }

      for (const p of cur.platforms) {
        if (!p.alive) continue;
        const sx = Math.round(p.x - cameraX);
        if (sx + p.w < -20 || sx > W + 20) continue;
        if (p.pipe) {
          ctx.fillStyle = '#146b2c'; ctx.fillRect(sx + 4, p.y + 14, p.w - 8, p.h - 14);
          ctx.fillStyle = '#2db850'; ctx.fillRect(sx + 6, p.y + 14, p.w - 16, p.h - 14);
          ctx.fillStyle = '#1d8a3c'; ctx.fillRect(sx, p.y, p.w, 16);
          ctx.fillStyle = '#30c457'; ctx.fillRect(sx + 2, p.y + 2, p.w - 8, 12);
          ctx.fillStyle = '#8ef5a8'; ctx.fillRect(sx + 8, p.y + 2, 7, p.h - 4);
        } else if (p.bridge) {
          ctx.fillStyle = '#b5651d'; ctx.fillRect(sx, p.y, p.w, p.h);
          ctx.fillStyle = '#ffd166';
          for (let bx = 0; bx < p.w; bx += 22) ctx.fillRect(sx + bx + 4, p.y + 4, 14, 5);
        } else if (p.stair) {
          ctx.fillStyle = '#9c5221'; ctx.fillRect(sx, p.y, p.w, p.h);
          ctx.strokeStyle = '#e09f5a'; ctx.strokeRect(sx + 1, p.y + 1, p.w - 2, p.h - 2);
        } else {
          ctx.fillStyle = cur.theme === 'castle' ? '#4a4e69' : '#b85d38';
          ctx.fillRect(sx, p.y, p.w, p.h);
          ctx.fillStyle = cur.theme === 'castle' ? '#7b809a' : '#40b857';
          ctx.fillRect(sx, p.y, p.w, 10);
        }
      }

      for (const b of cur.blocks) {
        if (b.broken) continue;
        const bx = Math.round(b.x - cameraX), by = Math.round(b.y - (b.bump > 0 ? 6 : 0));
        if (bx < -40 || bx > W + 40) continue;
        if (b.kind === 'q') {
          ctx.fillStyle = b.used ? '#6b5e54' : '#f4b41a';
          ctx.fillRect(bx, by, TILE, TILE);
          ctx.strokeStyle = '#3b2511'; ctx.lineWidth = 2; ctx.strokeRect(bx + 1, by + 1, TILE - 2, TILE - 2);
          if (!b.used) {
            ctx.fillStyle = '#fff5b8'; ctx.fillRect(bx + 4, by + 4, 3, 3); ctx.fillRect(bx + 25, by + 4, 3, 3);
            ctx.fillStyle = '#3b2511'; ctx.font = 'bold 18px monospace'; ctx.fillText('?', bx + 10, by + 23);
          }
        } else {
          ctx.fillStyle = '#b54d2b'; ctx.fillRect(bx, by, TILE, TILE);
          ctx.fillStyle = '#e68c5c'; ctx.fillRect(bx + 2, by + 2, 13, 12); ctx.fillRect(bx + 17, by + 2, 13, 12);
          ctx.fillRect(bx + 2, by + 17, 28, 12);
        }
      }

      for (const c of cur.coins) {
        if (c.taken) continue;
        const cx = Math.round(c.x - cameraX);
        if (cx < -30 || cx > W + 30) continue;
        const w = Math.max(4, Math.round(Math.abs(Math.cos(elapsed * 5 + c.x * 0.02)) * 14));
        ctx.fillStyle = '#ffd659'; ctx.fillRect(cx + 10 - w / 2, c.y + 2, w, 20);
      }

      for (const pk of pickups) {
        const px = Math.round(pk.x - cameraX), py = Math.round(pk.y);
        if (pk.kind === 'mushroom') {
          ctx.fillStyle = '#e63946'; ctx.beginPath(); ctx.arc(px + 12, py + 11, 11, Math.PI, 0); ctx.fill();
          ctx.fillStyle = '#ffffff'; ctx.fillRect(px + 8, py + 4, 8, 5);
          ctx.fillStyle = '#f5d0a9'; ctx.fillRect(px + 6, py + 11, 12, 12);
        } else {
          ctx.fillStyle = '#38b048'; ctx.fillRect(px + 10, py + 12, 4, 12);
          ctx.fillStyle = '#ff5722'; ctx.beginPath(); ctx.arc(px + 12, py + 9, 9, 0, Math.PI * 2); ctx.fill();
          ctx.fillStyle = '#ffeb3b'; ctx.beginPath(); ctx.arc(px + 12, py + 9, 4, 0, Math.PI * 2); ctx.fill();
        }
      }

      if (cur.flagX) {
        const fx = Math.round(cur.flagX - cameraX);
        if (fx > -40 && fx < W + 40) {
          ctx.fillStyle = '#e2e8f0'; ctx.fillRect(fx, 118, 6, 238);
          ctx.fillStyle = '#ffd659'; ctx.beginPath(); ctx.arc(fx + 3, 116, 8, 0, Math.PI * 2); ctx.fill();
          ctx.fillStyle = '#e63946'; ctx.fillRect(fx + 6, 126, 38, 24);
        }
      }
      if (cur.axe && !cur.axe.triggered) {
        const ax = Math.round(cur.axe.x - cameraX), ay = Math.round(cur.axe.y);
        ctx.fillStyle = '#8d5524'; ctx.fillRect(ax + 10, ay + 4, 6, 30);
        ctx.fillStyle = Math.floor(elapsed * 8) % 2 ? '#ffe066' : '#f4a261'; ctx.fillRect(ax + 2, ay, 22, 14);
      }

      for (const e of cur.enemies) {
        if (!e.alive) continue;
        const ex = Math.round(e.x - cameraX), ey = Math.round(e.y);
        if (ex < -40 || ex > W + 40) continue;
        if (e.kind === 'goomba') {
          drawSprite(ctx, GOOMBA_SPRITE, GOOMBA_PAL, ex, ey + 2, 2, Math.floor(elapsed * 6) % 2 === 1);
        } else if (e.shell) {
          ctx.fillStyle = '#1b4332'; ctx.fillRect(ex + 1, ey + 1, 24, 19);
          ctx.fillStyle = '#2f9e44'; ctx.fillRect(ex + 3, ey + 3, 20, 15);
          ctx.fillStyle = '#ffe066'; ctx.fillRect(ex + 7, ey + 6, 12, 9);
        } else {
          ctx.fillStyle = '#1b4332'; ctx.fillRect(ex + 3, ey + 8, 22, 22);
          ctx.fillStyle = '#2f9e44'; ctx.fillRect(ex + 5, ey + 10, 18, 18);
          ctx.fillStyle = '#ffe066'; ctx.fillRect(ex + (e.vx > 0 ? 15 : 2), ey + 1, 11, 11);
          ctx.fillStyle = '#111'; ctx.fillRect(ex + (e.vx > 0 ? 21 : 4), ey + 4, 3, 3);
        }
      }

      if (cur.boss && cur.boss.alive) {
        const bx = Math.round(cur.boss.x - cameraX), by = Math.round(cur.boss.y);
        ctx.fillStyle = '#1b4332'; ctx.fillRect(bx - 2, by - 2, cur.boss.w + 4, cur.boss.h + 4);
        ctx.fillStyle = cur.boss.flash > 0 ? '#ffffff' : '#2b9348'; ctx.fillRect(bx, by, cur.boss.w, cur.boss.h);
        ctx.fillStyle = '#ff5722'; ctx.fillRect(bx + 6, by - 7, 12, 9); ctx.fillRect(bx + 28, by - 7, 12, 9);
        ctx.fillStyle = '#ffe066'; ctx.fillRect(bx + 8, by + 16, 12, 10); ctx.fillRect(bx + 6, by + 34, 26, 14);
        ctx.fillStyle = '#111'; ctx.fillRect(bx + 10, by + 19, 4, 4);
      }

      for (const bf of bossFlames) {
        ctx.fillStyle = '#ff5722'; ctx.fillRect(Math.round(bf.x - cameraX - 10), Math.round(bf.y - 6), 20, 12);
        ctx.fillStyle = '#ffeb3b'; ctx.fillRect(Math.round(bf.x - cameraX - 5), Math.round(bf.y - 3), 10, 6);
      }
      for (const fb of fireballs) {
        ctx.fillStyle = '#ff6d00'; ctx.beginPath(); ctx.arc(Math.round(fb.x - cameraX), Math.round(fb.y), 6, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#fff59d'; ctx.fillRect(Math.round(fb.x - cameraX) - 2, Math.round(fb.y) - 2, 4, 4);
      }

      // High-Detail Hero Sprite!
      if (hero.invincible <= 0 || Math.floor(elapsed * 16) % 2 === 0) {
        const hx = Math.round(hero.x - cameraX), hy = Math.round(hero.y);
        const scale = hero.form === 'small' ? 2 : 2.75;
        const spr = !hero.onGround ? HERO_JUMP : (Math.abs(hero.vx) > 20 && Math.floor(hero.anim) % 2 === 1 ? HERO_RUN : HERO_STAND);
        drawSprite(ctx, spr, hero.form === 'fire' ? PAL_FIRE : PAL_RED, hx - 1, hy + 1, scale, hero.facing < 0);
      }

      s.particles.draw(ctx, cameraX, 0);
      drawScanlines(ctx);
      ctx.restore();

      ctx.fillStyle = 'rgba(10, 14, 24, 0.78)'; ctx.fillRect(10, 10, 344, 30);
      ctx.fillStyle = '#ffe066'; ctx.font = 'bold 13px ui-monospace, Menlo, "PingFang SC", sans-serif';
      const formLabel = hero.form === 'fire' ? '🔥火焰' : hero.form === 'big' ? '🍄变大' : '常规';
      ctx.fillText(`命 ${hero.lives}  金币 ${coinsCollected}  形态 ${formLabel}  ${stageIndex + 1}/2关`, 20, 29);

      if (cur.boss && cur.boss.alive && hero.x > 1360) {
        drawBar(ctx, W - 166, 16, 152, 14, cur.boss.hp / cur.boss.maxHp, '#ff5722');
      } else {
        drawBar(ctx, W - 166, 18, 152, 10, hero.x / (cur.length - 120), '#ffd659');
      }

      s.banner.draw(ctx);
      api.status(`${cur.name} · 生命 ${hero.lives} · 金币 ${coinsCollected} · ${formLabel}`);
    });

    return {
      getState: () => ({
        stage: stageIndex + 1, score, coins: coinsCollected, bridgeCollapsed,
        hero: { x: Math.round(hero.x), y: Math.round(hero.y), form: hero.form, lives: hero.lives, onGround: hero.onGround },
        bossHp: cur.boss ? cur.boss.hp : 0,
        aliveEnemies: cur.enemies.filter(e => e.alive).length
      })
    };
  });
})(typeof window !== 'undefined' ? window : globalThis);
