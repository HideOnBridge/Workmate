(function (global) {
  'use strict';
  const { W, H, clamp, drawSprite, drawScanlines, drawBar, createScreen } = global.RetroCore;

  const WORLD_W = 2400;
  const Z_MIN = 232;
  const Z_MAX = 382;
  const GRAVITY = 1280;

  function canStrike25D(attacker, target, reachX, reachZ = 28) {
    const dx = target.x - attacker.x;
    const inFront = attacker.facing > 0 ? (dx >= -14 && dx <= reachX) : (dx <= 14 && dx >= -reachX);
    return inFront && Math.abs(target.z - attacker.z) <= reachZ && Math.abs((target.y || 0) - (attacker.y || 0)) <= 44;
  }

  function nextComboDamage(step, hasWeapon) {
    const base = [14, 17, 26][clamp(step, 0, 2)];
    return base + (hasWeapon ? 11 : 0);
  }

  function buildZones() {
    return [
      {
        lockX: 0, title: '区域 1 · 热血高校校门',
        electricPosts: [],
        enemies: [
          { x: 470, z: 290, kind: 'punk', hp: 48, maxHp: 48, atk: 8, speed: 95, name: '冷峰小弟' },
          { x: 560, z: 345, kind: 'punk', hp: 48, maxHp: 48, atk: 8, speed: 100, name: '不良少年' },
          { x: 640, z: 268, kind: 'punk', hp: 54, maxHp: 54, atk: 9, speed: 102, name: '板寸阿虎' }
        ],
        drops: [{ x: 410, z: 325, kind: 'bat' }]
      },
      {
        lockX: 560, title: '区域 2 · 热血商店街',
        electricPosts: [],
        enemies: [
          { x: 1060, z: 280, kind: 'kicker', hp: 58, maxHp: 58, atk: 10, speed: 122, name: '旋风阿明' },
          { x: 1140, z: 350, kind: 'punk', hp: 52, maxHp: 52, atk: 9, speed: 102, name: '街头混混' },
          { x: 1210, z: 300, kind: 'kicker', hp: 60, maxHp: 60, atk: 10, speed: 125, name: '飞腿阿强' },
          { x: 960, z: 340, kind: 'punk', hp: 52, maxHp: 52, atk: 9, speed: 100, name: '不良少年' }
        ],
        drops: [{ x: 890, z: 305, kind: 'bento' }]
      },
      {
        lockX: 1140, title: '区域 3 · 夜市电墙铁桥',
        electricPosts: [{ x: 1210, z: 248 }, { x: 1785, z: 248 }],
        enemies: [
          { x: 1640, z: 270, kind: 'bruiser', hp: 92, maxHp: 92, atk: 14, speed: 82, name: '铁柱大汉' },
          { x: 1730, z: 345, kind: 'kicker', hp: 62, maxHp: 62, atk: 11, speed: 128, name: '暴走飞车党' },
          { x: 1800, z: 290, kind: 'punk', hp: 56, maxHp: 56, atk: 10, speed: 105, name: '暴走族' },
          { x: 1500, z: 335, kind: 'kicker', hp: 60, maxHp: 60, atk: 11, speed: 125, name: '夜袭手' }
        ],
        drops: [{ x: 1470, z: 280, kind: 'pipe' }, { x: 1620, z: 360, kind: 'bento' }]
      },
      {
        lockX: 1680, title: '决战 · 热血格斗擂台',
        electricPosts: [{ x: 1735, z: 248 }, { x: 2335, z: 248 }],
        enemies: [
          { x: 2140, z: 275, kind: 'kicker', hp: 62, maxHp: 62, atk: 11, speed: 122, name: '双龙护卫' },
          { x: 2180, z: 355, kind: 'bruiser', hp: 88, maxHp: 88, atk: 13, speed: 86, name: '门神大雄' },
          { x: 2260, z: 310, kind: 'boss', hp: 190, maxHp: 190, atk: 16, speed: 118, name: '番长·龙一' }
        ],
        drops: [{ x: 1960, z: 350, kind: 'bento' }]
      }
    ];
  }

  // ==================== AUTHENTIC KUNIO-KUN / 热血格斗 16x20 PIXEL ART ====================
  // Signature big head (~50% height), bold black outline, flat-top/spiky hair,
  // thick angry eyebrows, white gakuran uniform, AND classic bug-eyed shock face!
  // Legend: O=black outline, H=hair, F=face/skin, S=skin shadow, W=eye white,
  //         E=pupil/angry brow, M=mouth, U=uniform jacket, D=uniform shadow,
  //         B=belt/buttons/inner shirt, P=pants, K=shoes
  const PAL_HERO = {
    O: '#101218', H: '#1d1e26', F: '#ffd0a4', S: '#dfa074', W: '#ffffff',
    E: '#11131a', M: '#c92a2a', U: '#f3f6fb', D: '#c4cfde', B: '#e03131', P: '#f3f6fb', K: '#2b2d38'
  };
  const PAL_PUNK = {
    O: '#101218', H: '#6e3b1e', F: '#f6c194', S: '#d49468', W: '#ffffff',
    E: '#11131a', M: '#a61e4d', U: '#2b4570', D: '#1b2c4a', B: '#ffd43b', P: '#223454', K: '#1e1e26'
  };
  const PAL_KICKER = {
    O: '#101218', H: '#c92a2a', F: '#f9c79b', S: '#d49468', W: '#ffffff',
    E: '#11131a', M: '#a61e4d', U: '#1e6b4f', D: '#124231', B: '#ffe066', P: '#194a38', K: '#1b1d24'
  };
  const PAL_BRUISER = {
    O: '#101218', H: '#3c2159', F: '#eab286', S: '#c28357', W: '#ffffff',
    E: '#11131a', M: '#9c2238', U: '#673078', D: '#451d52', B: '#ff922b', P: '#3e214a', K: '#17171f'
  };
  const PAL_BOSS = {
    O: '#101218', H: '#ffd43b', F: '#ffd0a4', S: '#dfa074', W: '#ffffff',
    E: '#11131a', M: '#e03131', U: '#1c202e', D: '#10131c', B: '#ff3b5c', P: '#1c202e', K: '#c92a2a'
  };
  const PAL_FLASH = {
    O: '#fff', H: '#fff', F: '#fff', S: '#fff', W: '#fff', E: '#fff', M: '#fff', U: '#fff', D: '#fff', B: '#fff', P: '#fff', K: '#fff'
  };

  // Classic Kunio Idle / Walk 1 (Big fierce head + white gakuran + clenched fists)
  const KUNIO_IDLE = [
    '...OOOOOOOOOO...',
    '..OHHHHHHHHHHO..',
    '.OHHHHHHHHHHHHO.',
    '.OHHFFFFFFFFHHO.',
    '.OHFFEOOFOOEFHO.',
    '.OOFWEEFFWEEFSO.',
    '..OFFFFFFFFFFO..',
    '..OFFFFMMFFFFO..',
    '...OOFFFFFFOO...',
    '....OOBBBBOO....',
    '..OOUUUBBUUUOO..',
    '.OOUUUDUUDUUUOO.',
    '.OFFOUUUBUUOFFO.',
    '..OOOUUUUUUOOO..',
    '...OODDDDDDOO...',
    '...OOPPOOPPOO...',
    '...OPPOO.OPPO...',
    '..OKKKO..OKKKO..',
    '..OOOOO..OOOOO..',
    '................'
  ];

  const KUNIO_WALK = [
    '...OOOOOOOOOO...',
    '..OHHHHHHHHHHO..',
    '.OHHHHHHHHHHHHO.',
    '.OHHFFFFFFFFHHO.',
    '.OHFFEOOFOOEFHO.',
    '.OOFWEEFFWEEFSO.',
    '..OFFFFFFFFFFO..',
    '..OFFFFMMFFFFO..',
    '...OOFFFFFFOO...',
    '....OOBBBBOO....',
    '..OOUUUBBUUUOO..',
    '.OOUUUUDUUUUUOO.',
    '.OFFOUUUBUUOFFO.',
    '...OOUUUUUUOO...',
    '...OODDDDDDOO...',
    '..OOPPO..OOPPO..',
    '.OPPOO....OOPPO.',
    '.OKKKO.....OKKKO',
    '.OOOOO.....OOOOO',
    '................'
  ];

  // Extended Punch pose!
  const KUNIO_PUNCH = [
    '...OOOOOOOOOO...',
    '..OHHHHHHHHHHO..',
    '.OHHHHHHHHHHHHO.',
    '.OHHFFFFFFFFHHO.',
    '.OHFFEOOFOOEFHO.',
    '.OOFWEEFFWEEFSO.',
    '..OFFFFFFFFFFO..',
    '..OFFFFMMFFFFO..',
    '...OOFFFFFFOO...',
    '....OOBBBBOO....',
    '..OOUUUBBUUUUUO.',
    '.OOUUUDUUUOOFFFO',
    '.OFFOUUUBUOOFFFO',
    '...OOUUUUUOOOOO.',
    '...OODDDDDDOO...',
    '..OOPPO..OOPPO..',
    '.OKKKO....OKKKO.',
    '.OOOOO....OOOOO.',
    '................',
    '................'
  ];

  // Roundhouse / Flying Kick pose!
  const KUNIO_KICK = [
    '..OOOOOOOOOO....',
    '.OHHHHHHHHHHO...',
    'OHHHHHHHHHHHHO..',
    'OHHFFFFFFFFHHO..',
    'OHFFEOOFOOEFHO..',
    'OOFWEEFFWEEFSO..',
    '.OFFFFFFFFFFO...',
    '.OFFFFMMFFFFO...',
    '..OOFFFFFFOO....',
    '...OOBBBBOO.....',
    '.OOUUUBBUUOO....',
    'OOUUUDUUUOO.....',
    '.OOOUUUUUPPPKKO.',
    '...OODDDPPPPKKO.',
    '..OOPPOOOOOOOO..',
    '..OKKKO.........',
    '..OOOOO.........',
    '................',
    '................',
    '................'
  ];

  // ICONIC NEKKETSU BUG-EYED SHOCKED "颜艺" FACE WHEN HIT / KNOCKED BACK!
  const KUNIO_HURT = [
    '...OOOOOOOOOO...',
    '..OHHHHHHHHHHO..',
    '.OHHHHHHHHHHHHO.',
    '.OHHFFFFFFFFHHO.',
    '.OOFWWWFFWWWFFO.',
    '.OOFWEWFFWEWFFO.',
    '.OOFWWWFFWWWFFO.',
    '..OFFFOMMOFFFO..',
    '...OOFOMMOFFO...',
    '....OOOBBOOO....',
    '.OFFOUUUBUUOFFO.',
    '..OOOUUDUUUOOO..',
    '...OOUUUUUUOO...',
    '...OODDDDDDOO...',
    '..OOPPO..OOPPO..',
    '.OKKKO....OKKKO.',
    '.OOOOO....OOOOO.',
    '................',
    '................',
    '................'
  ];

  // Downed flat on the asphalt (20x10)
  const KUNIO_DOWN = [
    '....................',
    '....................',
    '....................',
    '....OOOOOO..........',
    '..OOHHHHFFOOOOOO....',
    '.OHHFFWWFFUUUUUPPKO.',
    '.OHFFWEWMMUUBBUPPKO.',
    '..OOFFFFOODDDDOOOO..',
    '....OOOOOOOOOO......',
    '....................'
  ];

  global.Arcade.rules.retro.brawler = { Z_MIN, Z_MAX, canStrike25D, nextComboDamage, buildZones };

  global.Arcade.register('brawler', api => {
    const s = createScreen(api, {
      bgm: 'brawler',
      buttons: [
        { label: '←', key: 'ArrowLeft', action: 'left' },
        { label: '↑', key: 'ArrowUp', action: 'up' },
        { label: '↓', key: 'ArrowDown', action: 'down' },
        { label: '→', key: 'ArrowRight', action: 'right' },
        { label: '拳/举 · J', key: 'j', kind: 'action', action: 'punch' },
        { label: '腿 · K', key: 'k', kind: 'action', action: 'kick' },
        { label: '跳 · 空格', key: ' ', action: 'jump' },
        { label: '必杀 · L', key: 'l', kind: 'special', action: 'super' }
      ],
      hint: 'WASD/方向键 2.5D走位 · J 三连拳/举起倒地敌人砸人 · K 扫堂腿/补刀 · 空格 跳/飞踢 · L 必杀旋风腿'
    });

    const zones = buildZones();
    let zoneIdx = 0;
    let zoneActive = false;
    let cameraX = 0;
    let score = 0;
    let hitstop = 0;
    let totalKO = 0;
    let throwsLanded = 0;

    const player = {
      x: 110, z: 315, y: 0, vy: 0, facing: 1,
      hp: 100, maxHp: 100, sp: 50, maxSp: 100, lives: 2,
      weapon: null, weaponUses: 0,
      carrying: null, // lifted downed enemy!
      attackType: null, attackTimer: 0, attackHit: false,
      comboStep: 0, comboReset: 0, comboCount: 0, comboDisplayTimer: 0,
      invincible: 0.8, hurtTimer: 0, dashTimer: 0, lastTapDir: 0, lastTapAt: -10, anim: 0
    };

    const activeEnemies = [];
    const items = [];

    function spawnZone(idx) {
      zoneIdx = idx;
      zoneActive = true;
      const z = zones[idx];
      for (const e of z.enemies) {
        activeEnemies.push({
          ...e, y: 0, vy: 0, vx: 0, facing: -1,
          alive: true, state: 'chase', timer: 0.4, attackCd: 0.8 + api.random() * 0.6,
          hitFlash: 0, knocked: 0, downed: 0, thrown: false, windup: 0, anim: 0
        });
      }
      for (const d of z.drops) items.push({ ...d, taken: false });
      s.banner.show(z.title, idx === zones.length - 1 ? '⚠ 终极擂台决战！番长·龙一登场，小心电柱！' : '三连拳击倒敌人后按 J 可举起砸人！', 1.9, idx === zones.length - 1 ? '#ff4757' : '#ffca3a');
      if (idx === zones.length - 1) s.audio.play('boss');
    }

    spawnZone(0);

    function defeatEnemy(e) {
      if (!e.alive) return;
      e.alive = false;
      totalKO++;
      score += e.kind === 'boss' ? 800 : 150;
      api.score(score);
      s.audio.play(e.kind === 'boss' ? 'clear' : 'explosion');
      s.shake.trigger(e.kind === 'boss' ? 10 : 5, 0.25);
      s.particles.text(e.x, e.z - 66, 'K.O.!', '#70f3ff', 1.0);
    }

    function hurlCarried() {
      const target = player.carrying;
      if (!target) return;
      player.carrying = null;
      target.x = player.x + player.facing * 26;
      target.z = player.z;
      target.y = 32;
      target.vx = player.facing * 390;
      target.vy = 180;
      target.thrown = true;
      target.knocked = 0.65;
      target.downed = 0;
      throwsLanded++;
      player.attackType = 'punch';
      player.attackTimer = 0.22;
      player.attackHit = true;
      s.audio.play('throw');
      s.shake.trigger(5, 0.16);
      s.particles.text(player.x, player.z - 64, '热血过肩摔!', '#70f3ff', 0.9);
    }

    function startAttack(type) {
      if (player.attackTimer > 0 || player.hurtTimer > 0) return;

      // If carrying an enemy, J or K hurls them!
      if (player.carrying && (type === 'punch' || type === 'kick')) {
        hurlCarried();
        return;
      }

      if (type === 'super') {
        if (player.sp < 40) {
          s.particles.text(player.x, player.z - 54, '怒气不足(需40)', '#ffb4a2', 0.8);
          return;
        }
        if (player.carrying) hurlCarried();
        player.sp = Math.max(0, player.sp - 40);
        player.attackType = 'super';
        player.attackTimer = 0.44;
        player.attackHit = false;
        player.invincible = Math.max(player.invincible, 0.58);
        s.audio.play('super');
        s.shake.trigger(6, 0.25);
        s.particles.text(player.x, player.z - 62, '必杀·热血旋风腿!', '#ffe066', 0.95);
        return;
      }

      // Check lifting a downed enemy with J!
      if (type === 'punch' && player.y <= 2) {
        const downedTarget = activeEnemies.find(e => e.alive && e.downed > 0 && Math.abs(e.x - player.x) <= 44 && Math.abs(e.z - player.z) <= 28);
        if (downedTarget) {
          player.carrying = downedTarget;
          downedTarget.downed = 0;
          s.audio.play('pickup');
          s.particles.text(player.x, player.z - 62, '举起对手! 再按J砸出', '#ffe066', 0.9);
          return;
        }
      }

      if (player.y > 4) {
        player.attackType = 'airkick';
        player.attackTimer = 0.28;
        player.attackHit = false;
        s.audio.play('punch');
        return;
      }
      if (player.dashTimer > 0) {
        player.attackType = 'dash';
        player.attackTimer = 0.30;
        player.attackHit = false;
        player.dashTimer = 0;
        s.audio.play('heavy');
        s.particles.text(player.x, player.z - 54, '音速冲撞!', '#70f3ff', 0.7);
        return;
      }
      if (type === 'punch') {
        player.attackType = 'punch';
        player.attackTimer = 0.20;
        player.attackHit = false;
        player.comboReset = 0.78;
        s.audio.play(player.comboStep === 2 ? 'heavy' : 'punch');
      } else if (type === 'kick') {
        player.attackType = 'kick';
        player.attackTimer = 0.26;
        player.attackHit = false;
        s.audio.play('heavy');
      }
    }

    function tryJump() {
      if (player.y > 0 || player.hurtTimer > 0) return;
      player.vy = 475;
      s.audio.play('jump');
    }

    function resolvePlayerStrike() {
      const type = player.attackType;
      const isSuper = type === 'super';
      const reachX = isSuper ? 92 : type === 'kick' ? 70 : type === 'dash' ? 78 : type === 'airkick' ? 66 : (player.weapon ? 74 : 58);
      const reachZ = isSuper ? 46 : 30;
      let hitAny = false;

      for (const e of activeEnemies) {
        if (!e.alive || e === player.carrying) continue;
        // Downed ground stomp allowed with kick!
        if (e.downed > 0 && type !== 'kick' && !isSuper) continue;

        const inRange = isSuper
          ? (Math.abs(e.x - player.x) <= reachX && Math.abs(e.z - player.z) <= reachZ)
          : canStrike25D(player, e, reachX, reachZ);
        if (!inRange) continue;

        let dmg = 15;
        let launch = false;
        if (e.downed > 0) {
          dmg = 16;
          e.downed = 0.25;
        } else if (type === 'punch') {
          dmg = nextComboDamage(player.comboStep, !!player.weapon);
          if (player.comboStep === 2) launch = true;
        } else if (type === 'kick') {
          dmg = 20; launch = true;
        } else if (type === 'dash') {
          dmg = 28; launch = true;
        } else if (type === 'airkick') {
          dmg = 24; launch = true;
        } else if (type === 'super') {
          dmg = 42; launch = true;
        }

        e.hp -= dmg;
        e.hitFlash = 0.14;
        e.windup = 0;
        const pushDir = e.x >= player.x ? 1 : -1;
        e.vx = pushDir * (launch ? 270 : 120);
        if (launch) { e.vy = 270; e.knocked = 0.56; e.downed = 1.6; }
        else { e.knocked = 0.22; }

        hitAny = true;
        player.comboCount++;
        player.comboDisplayTimer = 1.65;
        player.sp = Math.min(player.maxSp, player.sp + (isSuper ? 0 : 11));
        score += dmg * 4 + player.comboCount * 5;
        api.score(score);
        s.particles.burst(api, e.x, e.z - 28 - e.y, launch ? 12 : 6, ['#ffe066', '#ff6b6b', '#ffffff'], 165);
        s.particles.text(e.x, e.z - 54 - e.y, '-' + dmg, launch ? '#ff6e59' : '#ffe066');

        if (e.hp <= 0) defeatEnemy(e);
      }

      if (hitAny) {
        hitstop = (type === 'super' || type === 'dash' || (type === 'punch' && player.comboStep === 2)) ? 0.048 : 0.024;
        s.shake.trigger(type === 'super' ? 6 : 3, 0.12);
        if (type === 'punch') {
          player.comboStep = (player.comboStep + 1) % 3;
          if (player.weapon) {
            player.weaponUses--;
            if (player.weaponUses <= 0) {
              player.weapon = null;
              s.particles.text(player.x, player.z - 52, '武器损坏', '#cbd5e1', 0.8);
            }
          }
        }
      }
    }

    function hurtPlayer(dmg, fromX) {
      if (player.invincible > 0) return;
      if (player.carrying) {
        player.carrying.y = 0;
        player.carrying.downed = 0.4;
        player.carrying = null;
      }
      player.hp -= dmg;
      player.hurtTimer = 0.30;
      player.invincible = 0.72;
      player.comboCount = 0;
      player.x = clamp(player.x + (player.x >= fromX ? 26 : -26), cameraX + 22, cameraX + W - 22);
      s.audio.play('hurt');
      s.shake.trigger(5, 0.18);
      s.particles.text(player.x, player.z - 56, '-' + dmg, '#ff4757');
      if (player.hp <= 0) {
        player.lives--;
        if (player.lives <= 0) {
          api.end('体力不支倒下！练好连招、举人砸人与旋风腿再来踢馆。', score);
          return;
        }
        player.hp = player.maxHp;
        player.sp = Math.max(player.sp, 50);
        player.invincible = 2.0;
        s.banner.show('热血再起！', `剩余机会 ${player.lives} · 怒气已充能`, 1.4, '#70f3ff');
      }
    }

    let elapsedClock = 0;
    s.onPress(key => {
      if (key === 'ArrowRight' || key === 'd') {
        if (player.lastTapDir === 1 && elapsedClock - player.lastTapAt < 0.28) player.dashTimer = 0.55;
        player.lastTapDir = 1; player.lastTapAt = elapsedClock;
      } else if (key === 'ArrowLeft' || key === 'a') {
        if (player.lastTapDir === -1 && elapsedClock - player.lastTapAt < 0.28) player.dashTimer = 0.55;
        player.lastTapDir = -1; player.lastTapAt = elapsedClock;
      }
      if (key === 'j' || key === 'z' || key === 'e') startAttack('punch');
      if (key === 'k' || key === 'x') startAttack('kick');
      if (key === 'l' || key === 'u') startAttack('super');
      if (key === ' ' || key === 'i') tryJump();
    });

    s.frame((dt, elapsed) => {
      elapsedClock = elapsed;
      if (hitstop > 0) {
        hitstop = Math.max(0, hitstop - dt);
        render(elapsed);
        return;
      }

      player.invincible = Math.max(0, player.invincible - dt);
      player.hurtTimer = Math.max(0, player.hurtTimer - dt);
      player.dashTimer = Math.max(0, player.dashTimer - dt);
      player.comboReset = Math.max(0, player.comboReset - dt);
      if (player.comboReset <= 0) player.comboStep = 0;
      player.comboDisplayTimer = Math.max(0, player.comboDisplayTimer - dt);
      if (player.comboDisplayTimer <= 0) player.comboCount = 0;

      if (s.held('Shift')) player.dashTimer = Math.max(player.dashTimer, 0.12);

      const left = s.held('ArrowLeft', 'a');
      const right = s.held('ArrowRight', 'd');
      const up = s.held('ArrowUp', 'w');
      const down = s.held('ArrowDown', 's');
      const mx = (right ? 1 : 0) - (left ? 1 : 0);
      const mz = (down ? 1 : 0) - (up ? 1 : 0);

      if (player.hurtTimer <= 0 && (player.attackTimer <= 0 || player.attackType === 'airkick' || player.attackType === 'dash' || player.attackType === 'super')) {
        const speedX = (player.dashTimer > 0 || player.attackType === 'dash') ? 295 : (player.carrying ? 155 : 198);
        const speedZ = player.carrying ? 102 : 128;
        if (mx !== 0 && player.attackType !== 'super') player.facing = mx;
        if (mx !== 0 || mz !== 0) player.anim += dt * 10;
        const lockRight = zoneActive ? zones[zoneIdx].lockX + W - 26 : WORLD_W - 26;
        player.x = clamp(player.x + mx * speedX * dt, cameraX + 24, lockRight);
        player.z = clamp(player.z + mz * speedZ * dt, Z_MIN, Z_MAX);
      }

      if (player.carrying) {
        player.carrying.x = player.x;
        player.carrying.z = player.z;
        player.carrying.y = 42 + player.y;
      }

      if (player.y > 0 || player.vy > 0) {
        player.vy -= GRAVITY * dt;
        player.y += player.vy * dt;
        if (player.y <= 0) { player.y = 0; player.vy = 0; }
      }

      if (player.attackTimer > 0) {
        player.attackTimer -= dt;
        if (!player.attackHit) {
          player.attackHit = true;
          resolvePlayerStrike();
        }
        if (player.attackTimer <= 0) {
          player.attackType = null;
          player.attackHit = false;
        }
      }

      // Pickups
      for (const item of items) {
        if (item.taken) continue;
        if (Math.abs(item.x - player.x) < 30 && Math.abs(item.z - player.z) < 24) {
          item.taken = true;
          if (item.kind === 'bento') {
            player.hp = Math.min(player.maxHp, player.hp + 38);
            s.audio.play('powerup');
            s.particles.text(item.x, item.z - 36, '美味便当 +38HP!', '#7ef7a5', 1.0);
          } else {
            player.weapon = item.kind;
            player.weaponUses = 10;
            s.audio.play('pickup');
            s.particles.text(item.x, item.z - 36, item.kind === 'pipe' ? '拾取铁管!' : '拾取木棒!', '#ffe066', 1.0);
          }
          score += 50;
          api.score(score);
        }
      }

      // Enemy AI & Thrown Bowling Collisions & Arena Electric Posts!
      const electricPosts = zones[zoneIdx].electricPosts || [];
      const living = activeEnemies.filter(e => e.alive);
      let attackers = 0;

      for (const e of living) {
        if (e === player.carrying) continue;
        e.hitFlash = Math.max(0, e.hitFlash - dt);
        e.knocked = Math.max(0, e.knocked - dt);
        e.attackCd = Math.max(0, e.attackCd - dt);

        if (e.y > 0 || e.vy > 0) {
          e.vy -= GRAVITY * dt;
          e.y += e.vy * dt;
          if (e.y <= 0) {
            e.y = 0;
            e.vy = 0;
            if (e.thrown) {
              e.thrown = false;
              e.hp -= 22;
              s.audio.play('heavy');
              s.shake.trigger(5, 0.14);
              s.particles.text(e.x, e.z - 36, '重摔 -22!', '#ff9f43');
              if (e.hp <= 0) { defeatEnemy(e); continue; }
            }
          }
        }

        if (e.knocked > 0) {
          e.x = clamp(e.x + e.vx * dt, cameraX + 20, cameraX + W - 20);
          e.vx *= Math.pow(0.88, dt * 60);

          // Thrown enemy bowls down other enemies!
          if (e.thrown) {
            for (const other of living) {
              if (other === e || !other.alive || other === player.carrying) continue;
              if (Math.abs(other.x - e.x) < 34 && Math.abs(other.z - e.z) < 28 && other.knocked <= 0) {
                other.hp -= 28;
                other.hitFlash = 0.18;
                other.vx = (e.vx >= 0 ? 1 : -1) * 240;
                other.vy = 240;
                other.knocked = 0.5;
                other.downed = 1.3;
                score += 120;
                api.score(score);
                s.audio.play('heavy');
                s.particles.text(other.x, other.z - 52, '砸人连击 -28!', '#70f3ff');
                if (other.hp <= 0) defeatEnemy(other);
              }
            }
          }

          // Electric Arena Post shock!
          for (const post of electricPosts) {
            if (Math.abs(e.x - post.x) < 28 && Math.abs(e.z - post.z) < 36 && e.hitFlash <= 0) {
              e.hp -= 20;
              e.hitFlash = 0.25;
              e.vx = -e.vx * 0.7;
              score += 100;
              api.score(score);
              s.audio.play('shock');
              s.particles.burst(api, post.x, post.z - 22, 14, ['#70f3ff', '#ffe066', '#ffffff'], 180);
              s.particles.text(e.x, e.z - 56, '⚡触电 -20!', '#70f3ff');
              if (e.hp <= 0) defeatEnemy(e);
            }
          }
          continue;
        }

        if (e.downed > 0) {
          e.downed -= dt;
          continue;
        }

        e.facing = player.x < e.x ? -1 : 1;

        if (e.windup > 0) {
          e.windup -= dt;
          if (e.windup <= 0) {
            e.attackCd = e.kind === 'boss' ? 1.05 : 1.35;
            if (Math.abs(e.x - player.x) <= 58 && Math.abs(e.z - player.z) <= 26 && player.y < 24) {
              hurtPlayer(e.atk, e.x);
              if (player.lives <= 0) return;
            }
          }
          continue;
        }

        const dx = player.x - e.x;
        const dz = player.z - e.z;
        const desiredX = e.x < player.x ? player.x - 44 : player.x + 44;
        if (attackers < 2) {
          attackers++;
          if (Math.abs(dx) <= 52 && Math.abs(dz) <= 22 && e.attackCd <= 0) {
            e.windup = e.kind === 'boss' ? 0.30 : 0.36;
          } else {
            const stepX = clamp(desiredX - e.x, -1, 1);
            const stepZ = clamp(dz, -1, 1);
            e.x = clamp(e.x + stepX * e.speed * dt, cameraX + 22, cameraX + W - 22);
            e.z = clamp(e.z + stepZ * (e.speed * 0.72) * dt, Z_MIN, Z_MAX);
            e.anim += dt * 8;
          }
        } else {
          const orbitX = player.x + (e.x < player.x ? -130 : 130);
          e.x = clamp(e.x + clamp(orbitX - e.x, -1, 1) * (e.speed * 0.6) * dt, cameraX + 22, cameraX + W - 22);
          e.anim += dt * 6;
        }
      }

      if (zoneActive && activeEnemies.every(e => !e.alive)) {
        zoneActive = false;
        activeEnemies.length = 0;
        if (zoneIdx === zones.length - 1) {
          api.end('击败高校番长·龙一！你已成为热血格斗最强王者！', score);
          return;
        }
        s.audio.play('pickup');
        s.particles.text(cameraX + W - 90, 140, 'GO → 前进!', '#ffe066', 1.6);
      }

      if (!zoneActive) {
        const nextZone = zones[zoneIdx + 1];
        cameraX = clamp(player.x - W * 0.32, cameraX, nextZone ? nextZone.lockX : WORLD_W - W);
        if (nextZone && cameraX >= nextZone.lockX - 8) {
          cameraX = nextZone.lockX;
          spawnZone(zoneIdx + 1);
        }
      }

      render(elapsed);
      api.status(`区域 ${zoneIdx + 1}/4 · 生命 ${player.lives} · HP ${player.hp} · 怒气 ${Math.floor(player.sp)} · KO ${totalKO}`);
    });

    function render(elapsed) {
      const ctx = s.ctx;
      const sh = s.shake.offset(elapsed);
      ctx.save();
      ctx.translate(sh.x, sh.y);

      const sky = ctx.createLinearGradient(0, 0, 0, 210);
      sky.addColorStop(0, '#27173f');
      sky.addColorStop(0.65, '#9d3247');
      sky.addColorStop(1, '#f0944d');
      ctx.fillStyle = sky;
      ctx.fillRect(0, 0, W, 210);

      // Detailed Japanese Showa street & Dojo facade
      const shops = ['热血高校', '热血拉面', '红白机厅', '武道用品', '夜市铁桥', '热血道场'];
      for (let i = 0; i < 12; i++) {
        const bx = Math.round(i * 220 - cameraX);
        if (bx + 220 < -20 || bx > W + 20) continue;
        ctx.fillStyle = i % 2 === 0 ? '#363b52' : '#4a384a';
        ctx.fillRect(bx + 6, 70, 206, 142);
        ctx.fillStyle = '#23283b';
        ctx.fillRect(bx + 18, 126, 180, 86);
        // Illuminated shop windows
        ctx.fillStyle = '#3d4c6b';
        ctx.fillRect(bx + 28, 138, 66, 46);
        ctx.fillRect(bx + 114, 138, 72, 46);
        // Retro awning & neon sign
        ctx.fillStyle = i % 2 === 0 ? '#d92b3a' : '#e88b35';
        ctx.fillRect(bx + 32, 86, 152, 26);
        ctx.strokeStyle = '#ffe066'; ctx.lineWidth = 1.5; ctx.strokeRect(bx + 32, 86, 152, 26);
        ctx.fillStyle = '#fff9e6';
        ctx.font = 'bold 13px "PingFang SC", sans-serif';
        ctx.textAlign = 'center';
        ctx.fillText(shops[i % shops.length], bx + 108, 104);
      }
      ctx.textAlign = 'left';

      // Tiled sidewalk & curb
      ctx.fillStyle = '#6c778c'; ctx.fillRect(0, 208, W, 26);
      ctx.fillStyle = '#475063'; ctx.fillRect(0, 232, W, 5);
      for (let x = -Math.round(cameraX % 36); x < W; x += 36) {
        ctx.fillStyle = '#586275'; ctx.fillRect(x, 208, 2, 24);
      }
      // Asphalt road
      ctx.fillStyle = '#2b313e'; ctx.fillRect(0, 237, W, H - 237);
      ctx.fillStyle = '#e0bb4f';
      for (let x = -Math.round(cameraX % 80); x < W; x += 80) ctx.fillRect(x, 316, 42, 4);

      // Electric Arena Posts (Zones 3 & 4)
      for (const post of (zones[zoneIdx].electricPosts || [])) {
        const px = Math.round(post.x - cameraX), py = post.z;
        ctx.fillStyle = '#475569'; ctx.fillRect(px - 8, py - 58, 16, 58);
        const zap = Math.floor(elapsed * 16) % 2 === 0;
        ctx.fillStyle = zap ? '#70f3ff' : '#ffe066';
        ctx.fillRect(px - 10, py - 62, 20, 12);
        ctx.strokeStyle = zap ? '#70f3ff' : '#ffe066';
        ctx.lineWidth = 2;
        ctx.beginPath(); ctx.moveTo(px - 12, py - 42); ctx.lineTo(px + 12, py - 24); ctx.stroke();
      }

      // Depth-sorted entities
      const renderables = [];
      for (const item of items) {
        if (!item.taken) renderables.push({ z: item.z, draw: () => {
          const ix = Math.round(item.x - cameraX), iy = Math.round(item.z);
          ctx.fillStyle = 'rgba(0,0,0,0.35)'; ctx.fillRect(ix - 13, iy - 3, 26, 6);
          if (item.kind === 'bento') {
            ctx.fillStyle = '#d93838'; ctx.fillRect(ix - 12, iy - 17, 24, 15);
            ctx.fillStyle = '#fff5d9'; ctx.fillRect(ix - 9, iy - 14, 18, 9);
            ctx.fillStyle = '#ff6b6b'; ctx.fillRect(ix - 3, iy - 12, 6, 5);
          } else {
            ctx.fillStyle = item.kind === 'pipe' ? '#b8c7dc' : '#c68b59';
            ctx.fillRect(ix - 18, iy - 11, 36, 7);
            ctx.fillStyle = '#101218'; ctx.strokeRect(ix - 18, iy - 11, 36, 7);
          }
        }});
      }

      for (const e of activeEnemies) {
        if (!e.alive) continue;
        renderables.push({ z: e.z + (e === player.carrying ? 2 : 0), draw: () => {
          const ex = Math.round(e.x - cameraX), ey = Math.round(e.z - e.y);
          if (e !== player.carrying) {
            ctx.fillStyle = 'rgba(0,0,0,0.42)';
            ctx.beginPath(); ctx.ellipse(ex, e.z, 17, 6, 0, 0, Math.PI * 2); ctx.fill();
          }
          const scale = e.kind === 'boss' || e.kind === 'bruiser' ? 2.75 : 2.5;
          const pal = e.hitFlash > 0 ? PAL_FLASH
            : e.kind === 'boss' ? PAL_BOSS : e.kind === 'bruiser' ? PAL_BRUISER : e.kind === 'kicker' ? PAL_KICKER : PAL_PUNK;

          if (e.downed > 0 && e.y <= 1) {
            drawSprite(ctx, KUNIO_DOWN, pal, ex - 10 * scale, ey - 9 * scale, scale, e.facing < 0);
            ctx.fillStyle = '#ffe066';
            ctx.font = 'bold 11px monospace';
            ctx.fillText('★', ex - 14 + Math.sin(elapsed * 10) * 6, ey - 24);
          } else if (e.knocked > 0 || e === player.carrying || e.hitFlash > 0) {
            // Iconic bug-eyed shocked Kunio face!
            drawSprite(ctx, KUNIO_HURT, pal, ex - 8 * scale, ey - 19 * scale, scale, e.facing < 0);
          } else if (e.windup > 0) {
            drawSprite(ctx, KUNIO_PUNCH, pal, ex - 8 * scale, ey - 19 * scale, scale, e.facing < 0);
            ctx.strokeStyle = '#ff4757'; ctx.lineWidth = 2; ctx.strokeRect(ex - 18, ey - 48, 36, 48);
          } else {
            const spr = Math.floor(e.anim) % 2 === 0 ? KUNIO_IDLE : KUNIO_WALK;
            drawSprite(ctx, spr, pal, ex - 8 * scale, ey - 19 * scale, scale, e.facing < 0);
          }

          drawBar(ctx, ex - 20, ey - 20 * scale - 8, 40, 5, e.hp / e.maxHp, e.kind === 'boss' ? '#ff3b5c' : '#ff9f43');
        }});
      }

      renderables.push({ z: player.z, draw: () => {
        const px = Math.round(player.x - cameraX), py = Math.round(player.z - player.y);
        ctx.fillStyle = 'rgba(0,0,0,0.44)';
        ctx.beginPath(); ctx.ellipse(px, player.z, 17, 6, 0, 0, Math.PI * 2); ctx.fill();
        if (player.invincible <= 0 || Math.floor(elapsed * 16) % 2 === 0) {
          const scale = 2.55;
          let spr = KUNIO_IDLE;
          if (player.hurtTimer > 0) spr = KUNIO_HURT;
          else if (player.attackType === 'kick' || player.attackType === 'airkick' || player.attackType === 'super') spr = KUNIO_KICK;
          else if (player.attackType === 'punch' || player.attackType === 'dash') spr = KUNIO_PUNCH;
          else if (Math.floor(player.anim) % 2 === 1) spr = KUNIO_WALK;

          const flip = player.attackType === 'super' ? (Math.floor(elapsed * 24) % 2 === 0) : (player.facing < 0);
          drawSprite(ctx, spr, PAL_HERO, px - 8 * scale, py - 19 * scale, scale, flip);

          if (player.weapon) {
            ctx.fillStyle = player.weapon === 'pipe' ? '#c2d1e6' : '#d49a6a';
            ctx.fillRect(px + (player.facing > 0 ? 14 : -34), py - 24, 22, 6);
          }
          if (player.attackTimer > 0) {
            if (player.attackType === 'super') {
              ctx.strokeStyle = '#ffe066'; ctx.lineWidth = 4;
              ctx.beginPath(); ctx.arc(px, py - 24, 46 + Math.sin(elapsed * 45) * 6, 0, Math.PI * 2); ctx.stroke();
              ctx.strokeStyle = '#70f3ff'; ctx.lineWidth = 2;
              ctx.beginPath(); ctx.arc(px, py - 24, 34, 0, Math.PI * 2); ctx.stroke();
            } else {
              ctx.fillStyle = player.attackType === 'dash' ? '#70f3ff' : '#ffe066';
              const ax = px + (player.facing > 0 ? 18 : -44);
              ctx.fillRect(ax, py - 28, 26, 8);
            }
          }
        }
      }});

      renderables.sort((a, b) => a.z - b.z);
      for (const r of renderables) r.draw();

      s.particles.draw(ctx, cameraX, 0);
      drawScanlines(ctx);
      ctx.restore();

      // Nekketsu Fighter HUD
      ctx.fillStyle = 'rgba(10, 14, 24, 0.80)';
      ctx.fillRect(10, 10, 366, 44);
      ctx.fillStyle = '#ffe066';
      ctx.font = 'bold 12px "PingFang SC", sans-serif';
      ctx.fillText(`国夫 ×${player.lives}${player.weapon ? (player.weapon === 'pipe' ? ' [铁管]' : ' [木棒]') : ''}${player.carrying ? ' [举人中]' : ''}`, 18, 26);
      drawBar(ctx, 18, 32, 165, 12, player.hp / player.maxHp, player.hp < 30 ? '#ff4757' : '#5ee07e');
      ctx.fillStyle = '#70f3ff';
      ctx.fillText('怒气 SP', 198, 26);
      drawBar(ctx, 198, 32, 162, 12, player.sp / player.maxSp, player.sp >= 40 ? '#ffd659' : '#4a8fe7');

      if (player.comboCount >= 2) {
        ctx.fillStyle = '#ffe066';
        ctx.font = 'bold 22px ui-monospace, Menlo, sans-serif';
        ctx.fillText(`${player.comboCount} HIT!`, W - 135, 44);
      }

      const boss = activeEnemies.find(e => e.alive && e.kind === 'boss');
      if (boss) {
        ctx.fillStyle = 'rgba(10, 14, 24, 0.80)';
        ctx.fillRect(W - 230, 10, 220, 30);
        ctx.fillStyle = '#ff6e7a';
        ctx.font = 'bold 12px "PingFang SC", sans-serif';
        ctx.fillText('番长·龙一', W - 220, 29);
        drawBar(ctx, W - 152, 18, 132, 12, boss.hp / boss.maxHp, '#ff3b5c');
      } else if (!zoneActive && zoneIdx < zones.length - 1 && Math.floor(elapsed * 4) % 2 === 0) {
        ctx.fillStyle = '#ffe066';
        ctx.font = 'bold 20px ui-monospace, sans-serif';
        ctx.fillText('GO →', W - 82, 92);
      }

      s.banner.draw(ctx);
    }

    return {
      getState: () => ({
        zone: zoneIdx + 1, zoneActive, score, totalKO, throwsLanded, cameraX: Math.round(cameraX),
        player: {
          x: Math.round(player.x), z: Math.round(player.z), y: Math.round(player.y),
          hp: player.hp, sp: Math.round(player.sp), lives: player.lives,
          comboCount: player.comboCount, weapon: player.weapon, attackType: player.attackType,
          carrying: !!player.carrying
        },
        aliveEnemies: activeEnemies.filter(e => e.alive).length
      })
    };
  });
})(typeof window !== 'undefined' ? window : globalThis);
