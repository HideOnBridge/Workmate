(function (global) {
  'use strict';
  const { W, H, clamp, overlap, drawSprite, drawScanlines, drawBar, createScreen } = global.RetroCore;

  const GRAVITY = 1280;
  const STAMINA_DRAIN = 3.2;

  const FRUITS = {
    banana: { name: '香蕉', stamina: 18, pts: 60, color: '#ffe047' },
    apple: { name: '红苹果', stamina: 22, pts: 80, color: '#ff5252' },
    pineapple: { name: '菠萝', stamina: 28, pts: 120, color: '#ffa726' },
    meat: { name: '大烤肉', stamina: 45, pts: 200, color: '#d87a4a' }
  };

  function stepStamina(stamina, dt, moving) {
    const rate = moving ? STAMINA_DRAIN : STAMINA_DRAIN * 0.6;
    return Math.max(0, stamina - rate * dt);
  }

  function applyIslandHit(state) {
    if (state.fairy > 0 || state.invincible > 0) return { lostLife: false, brokeBoard: false };
    if (state.skateboard) {
      state.skateboard = false;
      state.invincible = 1.6;
      return { lostLife: false, brokeBoard: true };
    }
    state.lives--;
    return { lostLife: true, brokeBoard: false };
  }

  function buildIslandStages() {
    return [
      {
        name: 'STAGE 1 · 阳光海滩',
        skyTop: '#1e88e5', skyBottom: '#8ae3ff', groundColor: '#d9b56c', grassColor: '#3cb855',
        length: 2250, checkpointX: 1120,
        platforms: [
          { x: 0, y: 342, w: 680, h: 78 },
          { x: 750, y: 342, w: 470, h: 78 },
          { x: 900, y: 256, w: 130, h: 16 },
          { x: 1290, y: 342, w: 460, h: 78 },
          { x: 1460, y: 248, w: 140, h: 16 },
          { x: 1820, y: 342, w: 450, h: 78 }
        ],
        fruits: [
          { x: 220, y: 292, kind: 'banana' }, { x: 430, y: 274, kind: 'apple' },
          { x: 640, y: 292, kind: 'banana' }, { x: 940, y: 214, kind: 'pineapple' },
          { x: 1160, y: 292, kind: 'apple' }, { x: 1510, y: 204, kind: 'meat' },
          { x: 1710, y: 292, kind: 'banana' }, { x: 1960, y: 274, kind: 'pineapple' }
        ],
        eggs: [
          { x: 310, y: 304, reward: 'axe' },
          { x: 1050, y: 304, reward: 'skateboard' },
          { x: 1610, y: 304, reward: 'fairy' }
        ],
        enemies: [
          { x: 520, y: 316, type: 'snail', minX: 420, maxX: 640 },
          { x: 860, y: 310, type: 'snake', minX: 780, maxX: 1000 },
          { x: 1380, y: 316, type: 'fire', minX: 1380, maxX: 1380 },
          { x: 1670, y: 310, type: 'snail', minX: 1540, maxX: 1720 },
          { x: 1940, y: 310, type: 'snake', minX: 1850, maxX: 2080 }
        ],
        goalX: 2160, boss: null
      },
      {
        name: 'STAGE 2 · 椰林幽谷',
        skyTop: '#166a85', skyBottom: '#78d9c4', groundColor: '#9c7852', grassColor: '#2d9c67',
        length: 2350, checkpointX: 1180,
        platforms: [
          { x: 0, y: 342, w: 500, h: 78 },
          { x: 580, y: 312, w: 220, h: 108 },
          { x: 880, y: 342, w: 460, h: 78 },
          { x: 1020, y: 242, w: 140, h: 16 },
          { x: 1420, y: 300, w: 210, h: 120 },
          { x: 1710, y: 342, w: 640, h: 78 },
          { x: 1860, y: 244, w: 160, h: 16 }
        ],
        fruits: [
          { x: 240, y: 290, kind: 'apple' }, { x: 650, y: 262, kind: 'pineapple' },
          { x: 1070, y: 198, kind: 'meat' }, { x: 1280, y: 290, kind: 'banana' },
          { x: 1510, y: 252, kind: 'apple' }, { x: 1920, y: 200, kind: 'pineapple' },
          { x: 2100, y: 290, kind: 'banana' }
        ],
        eggs: [
          { x: 280, y: 304, reward: 'fireaxe' },
          { x: 960, y: 304, reward: 'skateboard' },
          { x: 1780, y: 304, reward: 'fairy' }
        ],
        enemies: [
          { x: 420, y: 312, type: 'frog', minX: 340, maxX: 470 },
          { x: 700, y: 220, type: 'crow', minX: 560, maxX: 840 },
          { x: 1120, y: 312, type: 'boulder', minX: 900, maxX: 1300 },
          { x: 1520, y: 270, type: 'fire', minX: 1520, maxX: 1520 },
          { x: 1950, y: 312, type: 'frog', minX: 1820, maxX: 2140 }
        ],
        goalX: 2250, boss: null
      },
      {
        name: 'STAGE 3 · 火山神殿',
        skyTop: '#2c132c', skyBottom: '#8c2d38', groundColor: '#4c3b47', grassColor: '#d95d39',
        length: 2300, checkpointX: 1080,
        platforms: [
          { x: 0, y: 342, w: 540, h: 78 },
          { x: 620, y: 342, w: 420, h: 78 },
          { x: 760, y: 248, w: 140, h: 16 },
          { x: 1110, y: 342, w: 460, h: 78 },
          { x: 1270, y: 244, w: 140, h: 16 },
          { x: 1640, y: 342, w: 660, h: 78 },
          { x: 1810, y: 252, w: 120, h: 16 }
        ],
        fruits: [
          { x: 220, y: 290, kind: 'pineapple' }, { x: 450, y: 290, kind: 'banana' },
          { x: 810, y: 204, kind: 'meat' }, { x: 1180, y: 290, kind: 'apple' },
          { x: 1320, y: 200, kind: 'meat' }, { x: 1710, y: 288, kind: 'pineapple' },
          { x: 1860, y: 208, kind: 'apple' }
        ],
        eggs: [
          { x: 260, y: 304, reward: 'fireaxe' },
          { x: 690, y: 304, reward: 'skateboard' },
          { x: 1490, y: 304, reward: 'fairy' }
        ],
        enemies: [
          { x: 430, y: 312, type: 'snake', minX: 310, maxX: 500 },
          { x: 920, y: 215, type: 'crow', minX: 700, maxX: 1020 },
          { x: 1260, y: 312, type: 'boulder', minX: 1140, maxX: 1520 },
          { x: 1410, y: 312, type: 'fire', minX: 1410, maxX: 1410 }
        ],
        goalX: 2210,
        boss: { x: 2090, y: 262, w: 58, h: 80, hp: 10, maxHp: 10, cd: 1.4, vy: 0, flash: 0 }
      }
    ];
  }

  // ==================== HIGH-DETAIL 16x20 MASTER HIGGINS EXPLORER SPRITES ====================
  // Iconic white/red baseball cap with brim, cheerful chubby face, tan belly, leafy grass skirt!
  const HERO_PAL = {
    O: '#141720', W: '#ffffff', R: '#e63946', S: '#ffcb9a', T: '#df9c6d',
    E: '#141720', H: '#5c3a21', M: '#c92a2a', G: '#2fb344', L: '#7ae883', K: '#5c3a21'
  };
  const HERO_IDLE = [
    '....OOOOOOOO....',
    '...OWWWWWWWWO...',
    '..OWWWRRRWWWOO..',
    '..ORRRRRRRRRRRO.',
    '..OOHSSSSSSSOO..',
    '..OOSSEESSEESO..',
    '..OOSSSSSSSSSO..',
    '...OOSSMMSSOO...',
    '..OOSSTTTSSOO...',
    '.OOSSTTTTTSSOO..',
    '.OOSSSTTTTSSSO..',
    '..OOOGGGGGGOO...',
    '..OOGLGLGLGLOO..',
    '..OGGLGLGLGGLO..',
    '..OOGGGGGGGGOO..',
    '...OOSOO..OSOO..',
    '...OSSO...OSSO..',
    '..OKKKO...OKKKO.',
    '..OOOOO...OOOOO.',
    '................'
  ];
  const HERO_RUN = [
    '....OOOOOOOO....',
    '...OWWWWWWWWO...',
    '..OWWWRRRWWWOO..',
    '..ORRRRRRRRRRRO.',
    '..OOHSSSSSSSOO..',
    '..OOSSEESSEESO..',
    '..OOSSSSSSSSSO..',
    '...OOSSMMSSOO...',
    '..OOSSTTTSSOO...',
    '.OOSSTTTTTSSOO..',
    '.OOSSSTTTTSSSO..',
    '..OOOGGGGGGOO...',
    '..OOGLGLGLGLOO..',
    '..OGGLGLGLGGLO..',
    '..OOGGGGGGGGOO..',
    '..OSSO....OSSO..',
    '.OKKKO.....OKKKO',
    '.OOOOO.....OOOOO',
    '................',
    '................'
  ];
  const HERO_SKATE = [
    '....OOOOOOOO....',
    '...OWWWWWWWWO...',
    '..OWWWRRRWWWOO..',
    '..ORRRRRRRRRRRO.',
    '..OOHSSSSSSSOO..',
    '..OOSSEESSEESO..',
    '..OOSSSSSSSSSO..',
    '...OOSSMMSSOO...',
    '..OOSSTTTSSOO...',
    '.OOSSTTTTTSSOO..',
    '..OOOGGGGGGOO...',
    '..OOGLGLGLGLOO..',
    '..OOGGGGGGGGOO..',
    '...OSSO..OSSO...',
    '..OKKKO..OKKKO..',
    '.ORRRRRRRRRRRRO.',
    'OYYYYRRRRRRYYYYO',
    '.OOOKKO..OKKOOO.',
    '...OOOO..OOOO...',
    '................'
  ];

  // Spotted Dinosaur Egg (14x16)
  const EGG_SPRITE = [
    '....OOOOOO....',
    '..OOWWWWWWO...',
    '.OWWWGGWWWWO..',
    '.OWWGGGGWWWO..',
    'OWWWWGGWWWWWO.',
    'OWWWWWWWWGWWO.',
    'OWWGGWWWGGWWO.',
    'OWWGGWWWGGWWO.',
    'OWWWWWWWWGWWO.',
    'OWWWGWWWWWWWO.',
    '.OWGGGWWWWWO..',
    '.OWWGGWWWWWO..',
    '..OWWWWWWWOO..',
    '...OOOOOOOO...',
    '..............',
    '..............'
  ];
  const EGG_PAL = { O: '#2d333b', W: '#fff8e1', G: '#43b859' };

  global.Arcade.rules.retro.island = { FRUITS, STAMINA_DRAIN, stepStamina, applyIslandHit, buildIslandStages };

  global.Arcade.register('island', api => {
    const s = createScreen(api, {
      bgm: 'island',
      buttons: [
        { label: '←', key: 'ArrowLeft', action: 'left' },
        { label: '→', key: 'ArrowRight', action: 'right' },
        { label: '扔斧 · J', key: 'j', kind: 'action', action: 'axe' },
        { label: '跳跃 · 空格', key: ' ', kind: 'special', action: 'jump' }
      ],
      hint: '←/→ 或 A/D 奔跑 · 空格/W/K 跳跃 · J/Z 投掷石斧 · 多吃水果维持体力、砸蛋抢滑板！'
    });

    const stages = buildIslandStages();
    let stageIndex = 0;
    let score = 0;
    let cameraX = 0;
    let fruitsEaten = 0;
    let eggsCracked = 0;
    let checkpointReached = false;

    const player = {
      x: 64, y: 304, w: 28, h: 38, vx: 0, vy: 0, facing: 1,
      onGround: true, lives: 3, stamina: 100,
      weapon: 'none', skateboard: false, fairy: 0, invincible: 1.2, throwCd: 0, anim: 0
    };

    let cur = null;
    let axes = [];
    let bossShots = [];

    function loadStage(idx, keepGear = true) {
      stageIndex = idx;
      const tpl = stages[idx];
      cur = {
        ...tpl,
        fruits: tpl.fruits.map(f => ({ ...f, taken: false })),
        eggs: tpl.eggs.map(e => ({ ...e, cracked: false })),
        enemies: tpl.enemies.map(e => ({
          ...e, alive: true, dir: -1, vy: 0, hopCd: 1.1, baseY: e.y,
          w: e.type === 'boulder' ? 28 : 26, h: e.type === 'fire' ? 28 : 26
        })),
        boss: tpl.boss ? { ...tpl.boss, alive: true } : null
      };
      axes = [];
      bossShots = [];
      checkpointReached = false;
      player.x = 64;
      player.y = 304;
      player.vx = 0;
      player.vy = 0;
      player.onGround = true;
      player.stamina = 100;
      player.invincible = 1.2;
      if (!keepGear) { player.weapon = 'none'; player.skateboard = false; player.fairy = 0; }
      cameraX = 0;
      s.banner.show(cur.name, cur.boss ? '穿越熔岩神殿，击败火山图腾救出公主！' : '吃水果保持体力，砸开巨蛋获取石斧与滑板！', 2.0, '#ffe066');
    }

    loadStage(0, false);

    function throwAxe() {
      if (player.weapon === 'none' || player.throwCd > 0 || axes.length >= 2) return;
      axes.push({
        x: player.x + (player.facing > 0 ? player.w : -8),
        y: player.y + 6,
        vx: player.facing * 315 + player.vx * 0.25,
        vy: -360,
        fire: player.weapon === 'fireaxe',
        rot: 0,
        life: 1.4
      });
      player.throwCd = 0.26;
      s.audio.play('shoot');
    }

    function tryJump() {
      if (!player.onGround) return;
      player.vy = player.skateboard ? -545 : -515;
      player.onGround = false;
      s.audio.play('jump');
    }

    function damagePlayer(reason) {
      const outcome = applyIslandHit(player);
      if (outcome.brokeBoard) {
        s.audio.play('hit');
        s.shake.trigger(5, 0.16);
        s.particles.burst(api, player.x + 14, player.y + 32, 12, ['#ff6b6b', '#ffe066', '#ffffff'], 160);
        s.particles.text(player.x + 14, player.y - 12, '滑板抵挡!', '#70f3ff');
        return;
      }
      if (!outcome.lostLife) return;
      s.audio.play('hurt');
      s.shake.trigger(7, 0.22);
      if (player.lives <= 0) {
        api.end(reason || '体力耗尽或遭遇危险！再挑战一次丛林大冒险。', score);
        return;
      }
      player.weapon = player.weapon === 'fireaxe' ? 'axe' : player.weapon;
      player.skateboard = false;
      player.stamina = 100;
      player.invincible = 2.0;
      player.x = checkpointReached ? cur.checkpointX : 64;
      player.y = 260;
      player.vx = 0;
      player.vy = 0;
      cameraX = clamp(player.x - 180, 0, Math.max(0, cur.length - W));
    }

    function crackEgg(egg) {
      if (egg.cracked) return;
      egg.cracked = true;
      eggsCracked++;
      s.audio.play('powerup');
      s.particles.burst(api, egg.x + 16, egg.y + 18, 14, ['#fff8dc', '#ffdf6b', '#7be396'], 150);
      if (egg.reward === 'axe') {
        player.weapon = player.weapon === 'fireaxe' ? 'fireaxe' : 'axe';
        s.particles.text(egg.x + 16, egg.y - 8, '获得石斧!', '#ffe066');
      } else if (egg.reward === 'fireaxe') {
        player.weapon = 'fireaxe';
        s.particles.text(egg.x + 16, egg.y - 8, '获得火斧!', '#ff7043');
      } else if (egg.reward === 'skateboard') {
        player.skateboard = true;
        s.particles.text(egg.x + 16, egg.y - 8, '超级滑板!', '#64e5ff');
      } else if (egg.reward === 'fairy') {
        player.fairy = 7.0;
        s.particles.text(egg.x + 16, egg.y - 8, '无敌守护星!', '#ffd1ff');
      }
      score += 120;
      api.score(score);
    }

    s.onPress(key => {
      if (key === ' ' || key === 'ArrowUp' || key === 'w' || key === 'k') tryJump();
      if (key === 'j' || key === 'z') throwAxe();
    });

    s.frame((dt, elapsed) => {
      player.throwCd = Math.max(0, player.throwCd - dt);
      player.invincible = Math.max(0, player.invincible - dt);
      player.fairy = Math.max(0, player.fairy - dt);

      const left = s.held('ArrowLeft', 'a');
      const right = s.held('ArrowRight', 'd');
      const moveDir = (right ? 1 : 0) - (left ? 1 : 0);

      const maxSpeed = player.skateboard ? 285 : 225;
      if (player.skateboard) {
        player.vx = moveDir < 0 ? 115 : maxSpeed;
        player.facing = 1;
      } else {
        player.vx = moveDir * maxSpeed;
        if (moveDir !== 0) player.facing = moveDir;
      }
      if (Math.abs(player.vx) > 15 && player.onGround) player.anim += dt * 11;

      if (!s.held(' ', 'ArrowUp', 'w', 'k') && player.vy < -220) {
        player.vy += GRAVITY * 0.9 * dt;
      }
      if (s.held('j', 'z')) throwAxe();

      player.stamina = stepStamina(player.stamina, dt, Math.abs(player.vx) > 20);
      if (player.stamina <= 0) {
        damagePlayer('体力耗尽倒在了岛上！路上要多吃水果补充体力。');
        if (player.lives <= 0) return;
      }

      const prevBottom = player.y + player.h;
      player.x = clamp(player.x + player.vx * dt, 8, cur.length - 30);
      player.vy = Math.min(720, player.vy + GRAVITY * dt);
      player.y += player.vy * dt;
      player.onGround = false;

      for (const p of cur.platforms) {
        if (player.x + player.w - 4 > p.x && player.x + 4 < p.x + p.w) {
          if (player.vy >= 0 && prevBottom <= p.y + 10 && player.y + player.h >= p.y) {
            player.y = p.y - player.h;
            player.vy = 0;
            player.onGround = true;
            break;
          }
        }
      }

      if (player.y > H + 18) {
        player.skateboard = false;
        player.fairy = 0;
        player.invincible = 0;
        damagePlayer('不慎掉入峡谷！掌握跳跃节奏再试一次。');
        if (player.lives <= 0) return;
      }

      if (!checkpointReached && player.x >= cur.checkpointX) {
        checkpointReached = true;
        s.audio.play('pickup');
        s.particles.text(cur.checkpointX, 270, '检查点已激活!', '#8cffb3', 1.1);
      }

      cameraX = clamp(player.x - W * 0.34, 0, Math.max(0, cur.length - W));

      const pBox = { x: player.x + 3, y: player.y + 4, w: player.w - 6, h: player.h - 4 };
      for (const f of cur.fruits) {
        if (f.taken) continue;
        if (overlap(pBox, { x: f.x, y: f.y, w: 22, h: 22 })) {
          f.taken = true;
          fruitsEaten++;
          const info = FRUITS[f.kind];
          player.stamina = Math.min(100, player.stamina + info.stamina);
          score += info.pts;
          api.score(score);
          s.audio.play('coin');
          s.particles.text(f.x + 10, f.y - 6, '+' + info.stamina + '体力', info.color);
        }
      }

      for (const egg of cur.eggs) {
        if (!egg.cracked && overlap(pBox, { x: egg.x, y: egg.y, w: 30, h: 36 })) {
          crackEgg(egg);
        }
      }

      for (let i = axes.length - 1; i >= 0; i--) {
        const a = axes[i];
        a.vy += 1080 * dt;
        a.x += a.vx * dt;
        a.y += a.vy * dt;
        a.rot += dt * 16;
        a.life -= dt;
        if (a.life <= 0 || a.y > H + 30) { axes.splice(i, 1); continue; }
        const aBox = { x: a.x - 10, y: a.y - 10, w: 20, h: 20 };

        for (const egg of cur.eggs) {
          if (!egg.cracked && overlap(aBox, { x: egg.x, y: egg.y, w: 30, h: 36 })) crackEgg(egg);
        }

        let hit = false;
        for (const e of cur.enemies) {
          if (!e.alive) continue;
          if (overlap(aBox, e)) {
            if (e.type === 'boulder' && !a.fire) { s.audio.play('hit'); hit = true; break; }
            e.alive = false;
            score += 100;
            api.score(score);
            s.audio.play('explosion');
            s.particles.burst(api, e.x + 12, e.y + 12, 10, ['#ffbd59', '#ff6347', '#fff'], 140);
            s.particles.text(e.x + 12, e.y - 6, '+100', '#ffe56b');
            hit = true;
            break;
          }
        }
        if (!hit && cur.boss && cur.boss.alive && overlap(aBox, cur.boss)) {
          cur.boss.hp -= a.fire ? 2 : 1;
          cur.boss.flash = 0.12;
          s.audio.play(cur.boss.hp <= 0 ? 'clear' : 'hit');
          if (cur.boss.hp <= 0) {
            cur.boss.alive = false;
            score += 1000;
            api.score(score);
            s.shake.trigger(9, 0.45);
            s.particles.burst(api, cur.boss.x + 29, cur.boss.y + 38, 30, ['#ff6347', '#ffe066', '#ffffff'], 230);
            s.banner.show('火山图腾已击破！', '快跑向终点救出小岛公主！', 2.0, '#7ef7a5');
          }
          hit = true;
        }
        if (hit) axes.splice(i, 1);
      }

      for (const e of cur.enemies) {
        if (!e.alive) continue;
        if (e.type === 'snail' || e.type === 'snake') {
          e.x += e.dir * (e.type === 'snake' ? 75 : 42) * dt;
          if (e.x < e.minX) { e.x = e.minX; e.dir = 1; }
          if (e.x > e.maxX) { e.x = e.maxX; e.dir = -1; }
        } else if (e.type === 'frog') {
          e.hopCd -= dt;
          if (e.hopCd <= 0 && e.y >= e.baseY) { e.vy = -340; e.hopCd = 1.35; }
          e.vy += 900 * dt;
          e.y = Math.min(e.baseY, e.y + e.vy * dt);
          if (e.y >= e.baseY) e.vy = 0;
        } else if (e.type === 'crow') {
          e.x += e.dir * 95 * dt;
          e.y = e.baseY + Math.sin(elapsed * 4.5 + e.x * 0.02) * 26;
          if (e.x < e.minX) e.dir = 1;
          if (e.x > e.maxX) e.dir = -1;
        } else if (e.type === 'boulder') {
          e.x -= 115 * dt;
          if (e.x < e.minX) e.x = e.maxX;
        }

        if (overlap(pBox, e)) {
          if (player.fairy > 0) {
            e.alive = false;
            score += 120;
            api.score(score);
            s.audio.play('explosion');
            s.particles.burst(api, e.x + 12, e.y + 12, 10, ['#ffd1ff', '#ffe066', '#fff'], 150);
          } else {
            damagePlayer('被岛上的危险生物拦住了！利用跳跃与石斧开路。');
            if (player.lives <= 0) return;
          }
        }
      }

      if (cur.boss && cur.boss.alive && player.x > 1620) {
        cur.boss.flash = Math.max(0, cur.boss.flash - dt);
        cur.boss.cd -= dt;
        if (cur.boss.cd <= 0) {
          cur.boss.cd = 1.45;
          bossShots.push({ x: cur.boss.x, y: cur.boss.y + 24, vx: -220, vy: -120 });
          s.audio.play('boss');
        }
        if (overlap(pBox, cur.boss)) {
          damagePlayer('被火山图腾击倒了！保持距离投掷火斧。');
          if (player.lives <= 0) return;
        }
      }
      for (let i = bossShots.length - 1; i >= 0; i--) {
        const bs = bossShots[i];
        bs.vy += 260 * dt;
        bs.x += bs.vx * dt;
        bs.y += bs.vy * dt;
        if (bs.y > H + 20 || bs.x < cameraX - 30) { bossShots.splice(i, 1); continue; }
        if (overlap(pBox, { x: bs.x - 8, y: bs.y - 8, w: 16, h: 16 })) {
          bossShots.splice(i, 1);
          damagePlayer('被图腾火球击中！');
          if (player.lives <= 0) return;
        }
      }

      if (player.x >= cur.goalX && (!cur.boss || !cur.boss.alive)) {
        const bonus = Math.round(player.stamina * 5);
        score += 300 + bonus;
        api.score(score);
        s.audio.play('clear');
        if (stageIndex + 1 < stages.length) {
          loadStage(stageIndex + 1, true);
          return;
        } else {
          api.end('成功救出小岛公主！冒险岛三关全通！', score);
          return;
        }
      }

      // Render
      const ctx = s.ctx;
      const sh = s.shake.offset(elapsed);
      ctx.save();
      ctx.translate(sh.x, sh.y);

      const sky = ctx.createLinearGradient(0, 0, 0, H);
      sky.addColorStop(0, cur.skyTop);
      sky.addColorStop(1, cur.skyBottom);
      ctx.fillStyle = sky;
      ctx.fillRect(0, 0, W, H);

      // Tropical clouds & distant ocean horizon
      ctx.fillStyle = 'rgba(255,255,255,0.28)';
      for (let i = 0; i < 8; i++) {
        const cx = Math.round(i * 210 - (cameraX * 0.25) % 210);
        ctx.fillRect(cx, 54 + (i % 3) * 24, 68, 16);
        ctx.fillRect(cx + 12, 44 + (i % 3) * 24, 42, 12);
      }

      // Layered palm trees
      for (let i = 0; i < 10; i++) {
        const px = Math.round(i * 180 - (cameraX * 0.5) % 180);
        ctx.fillStyle = stageIndex === 2 ? '#5c342e' : '#7a5230';
        ctx.fillRect(px + 20, 206, 12, 144);
        ctx.fillStyle = stageIndex === 2 ? '#7a453b' : '#9c6b3f';
        for (let py = 216; py < 336; py += 16) ctx.fillRect(px + 22, py, 8, 6);
        ctx.fillStyle = stageIndex === 2 ? '#a83c2b' : '#248f48';
        ctx.fillRect(px - 10, 196, 72, 16);
        ctx.fillStyle = stageIndex === 2 ? '#d95d39' : '#43c967';
        ctx.fillRect(px + 4, 184, 44, 14);
      }

      // Platforms with stone/sand bevels
      for (const p of cur.platforms) {
        const sx = Math.round(p.x - cameraX);
        if (sx + p.w < -20 || sx > W + 20) continue;
        ctx.fillStyle = cur.groundColor; ctx.fillRect(sx, p.y, p.w, p.h);
        ctx.fillStyle = 'rgba(0,0,0,0.12)';
        for (let rx = 0; rx < p.w; rx += 28) ctx.fillRect(sx + rx + 4, p.y + 18, 18, 10);
        ctx.fillStyle = cur.grassColor; ctx.fillRect(sx, p.y, p.w, 12);
        ctx.fillStyle = 'rgba(255,255,255,0.22)'; ctx.fillRect(sx, p.y, p.w, 3);
      }

      // Checkpoint totem
      const cpx = Math.round(cur.checkpointX - cameraX);
      if (cpx > -30 && cpx < W + 30) {
        ctx.fillStyle = checkpointReached ? '#7ef7a5' : '#b89f7d';
        ctx.fillRect(cpx, 286, 10, 56);
        ctx.fillStyle = checkpointReached ? '#ffe066' : '#857054';
        ctx.fillRect(cpx - 6, 280, 22, 14);
      }

      // Goal totem / Princess
      const gx = Math.round(cur.goalX - cameraX);
      if (gx > -40 && gx < W + 40) {
        ctx.fillStyle = '#ffe066'; ctx.fillRect(gx, 260, 12, 82);
        ctx.fillStyle = stageIndex === 2 ? '#ff7eb6' : '#ff5252'; ctx.fillRect(gx + 12, 262, 34, 24);
      }

      // Juicy Fruits
      for (const f of cur.fruits) {
        if (f.taken) continue;
        const fx = Math.round(f.x - cameraX), fy = Math.round(f.y + Math.sin(elapsed * 5 + f.x) * 3);
        if (fx < -30 || fx > W + 30) continue;
        ctx.fillStyle = '#181c26';
        ctx.beginPath(); ctx.arc(fx + 11, fy + 11, 11, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = FRUITS[f.kind].color;
        ctx.beginPath(); ctx.arc(fx + 11, fy + 11, 9, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = 'rgba(255,255,255,0.45)';
        ctx.fillRect(fx + 7, fy + 6, 4, 4);
        ctx.fillStyle = '#38b048'; ctx.fillRect(fx + 9, fy - 3, 5, 6);
      }

      // Spotted Dinosaur Eggs
      for (const egg of cur.eggs) {
        if (egg.cracked) continue;
        const ex = Math.round(egg.x - cameraX);
        if (ex < -40 || ex > W + 40) continue;
        drawSprite(ctx, EGG_SPRITE, EGG_PAL, ex + 1, egg.y + 8, 2, false);
      }

      // Enemies
      for (const e of cur.enemies) {
        if (!e.alive) continue;
        const ex = Math.round(e.x - cameraX), ey = Math.round(e.y);
        if (ex < -40 || ex > W + 40) continue;
        if (e.type === 'snail') {
          ctx.fillStyle = '#2d1e17'; ctx.fillRect(ex, ey + 6, 26, 20);
          ctx.fillStyle = '#e07a5f'; ctx.fillRect(ex + 2, ey + 8, 22, 16);
          ctx.fillStyle = '#f2cc8f'; ctx.fillRect(ex + 6, ey + 11, 12, 10);
          ctx.fillStyle = '#111'; ctx.fillRect(ex + (e.dir > 0 ? 19 : 4), ey + 12, 3, 3);
        } else if (e.type === 'snake') {
          ctx.fillStyle = '#241418'; ctx.fillRect(ex, ey + 3, 26, 22);
          ctx.fillStyle = '#e63946'; ctx.fillRect(ex + 2, ey + 5, 22, 18);
          ctx.fillStyle = '#ffe066'; ctx.fillRect(ex + (e.dir > 0 ? 16 : 4), ey + 8, 5, 5);
        } else if (e.type === 'fire') {
          const fl = Math.floor(elapsed * 12) % 2;
          ctx.fillStyle = '#ff5722'; ctx.fillRect(ex + 2, ey + (fl ? 2 : 6), 22, 22);
          ctx.fillStyle = '#ffeb3b'; ctx.fillRect(ex + 7, ey + 8, 12, 14);
        } else if (e.type === 'frog') {
          ctx.fillStyle = '#1b4332'; ctx.fillRect(ex, ey + 4, 26, 22);
          ctx.fillStyle = '#52b788'; ctx.fillRect(ex + 2, ey + 6, 22, 18);
          ctx.fillStyle = '#fff'; ctx.fillRect(ex + 5, ey + 8, 5, 5); ctx.fillRect(ex + 16, ey + 8, 5, 5);
        } else if (e.type === 'crow') {
          ctx.fillStyle = '#1e2236'; ctx.fillRect(ex, ey + 6, 26, 14);
          ctx.fillStyle = '#ffbe0b'; ctx.fillRect(ex + (e.dir > 0 ? 22 : -4), ey + 10, 6, 5);
        } else if (e.type === 'boulder') {
          ctx.fillStyle = '#4a5568'; ctx.beginPath(); ctx.arc(ex + 14, ey + 14, 14, 0, Math.PI * 2); ctx.fill();
          ctx.fillStyle = '#94a3b8'; ctx.fillRect(ex + 7, ey + 7, 7, 7);
        }
      }

      // Volcano Tiki Totem Boss
      if (cur.boss && cur.boss.alive) {
        const bx = Math.round(cur.boss.x - cameraX), by = Math.round(cur.boss.y);
        ctx.fillStyle = '#241418'; ctx.fillRect(bx - 2, by - 2, cur.boss.w + 4, cur.boss.h + 4);
        ctx.fillStyle = cur.boss.flash > 0 ? '#ffffff' : '#9e2a2b';
        ctx.fillRect(bx, by, cur.boss.w, cur.boss.h);
        ctx.fillStyle = '#ffbe0b';
        ctx.fillRect(bx + 8, by + 16, 15, 13); ctx.fillRect(bx + 35, by + 16, 15, 13);
        ctx.fillStyle = '#141720';
        ctx.fillRect(bx + 12, by + 20, 6, 6); ctx.fillRect(bx + 39, by + 20, 6, 6);
        ctx.fillStyle = '#ff5722'; ctx.fillRect(bx + 12, by + 48, 34, 16);
      }

      for (const bs of bossShots) {
        ctx.fillStyle = '#ff5722'; ctx.beginPath(); ctx.arc(Math.round(bs.x - cameraX), Math.round(bs.y), 8, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#fff176'; ctx.fillRect(Math.round(bs.x - cameraX) - 3, Math.round(bs.y) - 3, 6, 6);
      }

      // Spinning Stone / Fire Axes
      for (const a of axes) {
        ctx.save();
        ctx.translate(Math.round(a.x - cameraX), Math.round(a.y));
        ctx.rotate(a.rot);
        ctx.fillStyle = '#8d5524'; ctx.fillRect(-3, -11, 6, 22);
        ctx.fillStyle = a.fire ? '#ff5722' : '#d6e4f0'; ctx.fillRect(0, -11, 12, 11);
        ctx.fillStyle = a.fire ? '#ffe066' : '#ffffff'; ctx.fillRect(4, -9, 6, 6);
        ctx.restore();
      }

      // Master Higgins Explorer + Skateboard + Fairy Shield
      if (player.invincible <= 0 || Math.floor(elapsed * 16) % 2 === 0) {
        const px = Math.round(player.x - cameraX), py = Math.round(player.y);
        if (player.fairy > 0) {
          ctx.strokeStyle = Math.floor(elapsed * 14) % 2 ? '#ffe066' : '#ff99ff';
          ctx.lineWidth = 3;
          ctx.beginPath(); ctx.arc(px + 14, py + 19, 24, 0, Math.PI * 2); ctx.stroke();
        }
        const spr = player.skateboard ? HERO_SKATE : (Math.abs(player.vx) > 15 && Math.floor(player.anim) % 2 === 1 ? HERO_RUN : HERO_IDLE);
        drawSprite(ctx, spr, HERO_PAL, px - 2, py, 2, player.facing < 0);
      }

      s.particles.draw(ctx, cameraX, 0);
      drawScanlines(ctx);
      ctx.restore();

      // Classic Adventure Island Top Stamina HUD
      ctx.fillStyle = 'rgba(10, 16, 26, 0.78)';
      ctx.fillRect(10, 10, 396, 32);
      ctx.fillStyle = '#ffffff';
      ctx.font = 'bold 12px "PingFang SC", sans-serif';
      ctx.fillText(`命 ${player.lives}  体力`, 20, 30);
      const stamColor = player.stamina < 25 ? (Math.floor(elapsed * 8) % 2 ? '#ff4757' : '#ff9f43') : '#5ee07e';
      drawBar(ctx, 92, 18, 150, 14, player.stamina / 100, stamColor);
      const gearLabel = player.weapon === 'fireaxe' ? '🔥火斧' : player.weapon === 'axe' ? '🪓石斧' : '徒手';
      ctx.fillStyle = '#ffe066';
      ctx.fillText(`${gearLabel}${player.skateboard ? ' 🛹滑板' : ''}${player.fairy > 0 ? ' ✨无敌' : ''}`, 254, 30);

      if (cur.boss && cur.boss.alive && player.x > 1620) {
        drawBar(ctx, W - 166, 16, 152, 14, cur.boss.hp / cur.boss.maxHp, '#ff5722');
      } else {
        drawBar(ctx, W - 166, 18, 152, 10, player.x / cur.goalX, '#ffca3a');
      }

      s.banner.draw(ctx);
      api.status(`${cur.name} · 生命 ${player.lives} · 体力 ${Math.ceil(player.stamina)}% · 水果 ${fruitsEaten}`);
    });

    return {
      getState: () => ({
        stage: stageIndex + 1, score, fruitsEaten, eggsCracked, checkpointReached,
        player: {
          x: Math.round(player.x), y: Math.round(player.y), lives: player.lives,
          stamina: Math.round(player.stamina), weapon: player.weapon,
          skateboard: player.skateboard, fairy: Math.round(player.fairy * 10) / 10
        },
        bossHp: cur.boss ? cur.boss.hp : 0
      })
    };
  });
})(typeof window !== 'undefined' ? window : globalThis);
