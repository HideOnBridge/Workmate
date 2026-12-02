(function (global) {
  'use strict';
  const { W, H, clamp, overlap, drawSprite, drawSpriteRotated, drawScanlines, drawBar, createScreen } = global.RetroCore;

  const WORLD_W = 3560;
  const GRAVITY = 1280;
  const JUMP_VY = -525;
  const MOVE_SPEED = 208;
  const KONAMI = ['ArrowUp', 'ArrowUp', 'ArrowDown', 'ArrowDown', 'ArrowLeft', 'ArrowRight', 'ArrowLeft', 'ArrowRight'];

  const WEAPONS = {
    N: { name: '步枪', badge: 'N', cooldown: 0.22, speed: 530, damage: 1, color: '#fff3a8', size: 5 },
    R: { name: '连发弹', badge: 'R', cooldown: 0.11, speed: 630, damage: 1, color: '#ffae52', size: 6 },
    S: { name: '散弹枪', badge: 'S', cooldown: 0.25, speed: 510, damage: 1, color: '#ff5c5c', size: 6 },
    L: { name: '穿透激光', badge: 'L', cooldown: 0.29, speed: 710, damage: 2, color: '#70f3ff', size: 8, pierce: true },
    M: { name: '重机枪', badge: 'M', cooldown: 0.095, speed: 600, damage: 1, color: '#a8ff8c', size: 6 }
  };

  function aimVector(facing, left, right, up, down, onGround) {
    const hx = (right ? 1 : 0) - (left ? 1 : 0);
    const vy = (down ? 1 : 0) - (up ? 1 : 0);
    if (onGround && down && hx === 0) return { dx: facing, dy: 0, prone: true };
    if (hx === 0 && vy < 0) return { dx: 0, dy: -1, prone: false };
    if (hx === 0 && vy > 0 && !onGround) return { dx: 0, dy: 1, prone: false };
    if (hx !== 0 && vy !== 0) {
      const s = Math.SQRT1_2;
      return { dx: hx * s, dy: vy * s, prone: false };
    }
    return { dx: hx !== 0 ? hx : facing, dy: 0, prone: false };
  }

  function makePlayerBullets(x, y, aim, weaponKey) {
    const w = WEAPONS[weaponKey] || WEAPONS.N;
    const baseAngle = Math.atan2(aim.dy, aim.dx);
    if (weaponKey === 'S') {
      return [-0.28, -0.14, 0, 0.14, 0.28].map(off => ({
        x, y,
        vx: Math.cos(baseAngle + off) * w.speed,
        vy: Math.sin(baseAngle + off) * w.speed,
        damage: w.damage, size: w.size, color: w.color, pierce: false, life: 1.15
      }));
    }
    return [{
      x, y,
      vx: Math.cos(baseAngle) * w.speed,
      vy: Math.sin(baseAngle) * w.speed,
      damage: w.damage, size: w.size, color: w.color, pierce: !!w.pierce, life: 1.35
    }];
  }

  function buildStage() {
    const platforms = [
      // Zone 1: Classic Jungle Cliff & Waterfall
      { x: 0, y: 344, w: 460, h: 76, kind: 'jungle', thin: false },
      { x: 170, y: 254, w: 195, h: 18, kind: 'ledge', thin: true },
      { x: 390, y: 204, w: 155, h: 18, kind: 'ledge', thin: true },
      { x: 520, y: 344, w: 340, h: 76, kind: 'jungle', thin: false },
      { x: 605, y: 250, w: 195, h: 18, kind: 'ledge', thin: true },
      { x: 920, y: 344, w: 300, h: 76, kind: 'jungle', thin: false },
      { x: 975, y: 254, w: 175, h: 18, kind: 'ledge', thin: true },
      // Zone 2: Exploding Suspension Bridge!
      { x: 1220, y: 308, w: 140, h: 22, kind: 'bridge', thin: false, bridgeIndex: 0, fuse: -1, exploded: false },
      { x: 1360, y: 308, w: 140, h: 22, kind: 'bridge', thin: false, bridgeIndex: 1, fuse: -1, exploded: false },
      { x: 1500, y: 308, w: 140, h: 22, kind: 'bridge', thin: false, bridgeIndex: 2, fuse: -1, exploded: false },
      { x: 1640, y: 308, w: 140, h: 22, kind: 'bridge', thin: false, bridgeIndex: 3, fuse: -1, exploded: false },
      { x: 1410, y: 218, w: 175, h: 18, kind: 'steel', thin: true },
      { x: 1780, y: 344, w: 560, h: 76, kind: 'jungle', thin: false },
      { x: 1875, y: 250, w: 185, h: 18, kind: 'ledge', thin: true },
      { x: 2095, y: 196, w: 185, h: 18, kind: 'ledge', thin: true },
      // Zone 3: Red Falcon Fortress & Boss Gate
      { x: 2400, y: 344, w: 1160, h: 76, kind: 'fortress', thin: false },
      { x: 2495, y: 252, w: 175, h: 18, kind: 'steel', thin: true },
      { x: 2735, y: 210, w: 155, h: 18, kind: 'steel', thin: true },
      { x: 2935, y: 260, w: 145, h: 18, kind: 'steel', thin: true },
      { x: 3115, y: 214, w: 135, h: 18, kind: 'steel', thin: true }
    ];

    const capsules = [
      { triggerX: 200, weapon: 'R', spawned: false },
      { triggerX: 720, weapon: 'S', spawned: false },
      { triggerX: 1360, weapon: 'L', spawned: false },
      { triggerX: 1960, weapon: 'S', spawned: false },
      { triggerX: 2560, weapon: 'M', spawned: false }
    ];

    const enemySpawns = [
      { x: 430, y: 300, type: 'runner', hp: 1 },
      { x: 500, y: 160, type: 'sniper', hp: 2 },
      { x: 685, y: 206, type: 'sniper', hp: 2 },
      { x: 800, y: 300, type: 'runner', hp: 1 },
      { x: 1045, y: 222, type: 'turret', hp: 4 },
      { x: 1140, y: 300, type: 'runner', hp: 1 },
      { x: 1475, y: 174, type: 'sniper', hp: 2 },
      { x: 1660, y: 264, type: 'runner', hp: 1 },
      { x: 1955, y: 218, type: 'turret', hp: 4 },
      { x: 2155, y: 152, type: 'sniper', hp: 2 },
      { x: 2260, y: 300, type: 'runner', hp: 1 },
      { x: 2555, y: 220, type: 'turret', hp: 5 },
      { x: 2700, y: 300, type: 'runner', hp: 1 },
      { x: 2805, y: 166, type: 'sniper', hp: 2 },
      { x: 2985, y: 228, type: 'turret', hp: 5 }
    ];

    return { platforms, capsules, enemySpawns };
  }

  // ==================== HIGH-DETAIL 16x22 CONTRA COMMANDO SPRITES ====================
  // Legend: O=outline, H=hair, R=crimson headband, S=skin, T=skin shadow, E=eye,
  //         B=blue military pants, D=pants shadow, G=gun metal, L=gun highlight, K=boots/belt
  const HERO_PAL = {
    O: '#11141c', H: '#2b1d18', R: '#eb2f38', S: '#f7c194', T: '#cf8e63',
    E: '#111622', B: '#2968e0', D: '#1b439e', G: '#5c6b7e', L: '#cdd9e8', K: '#33251e'
  };

  // Standing / Aiming forward muscular bare-chested commando (16x22)
  const HERO_STAND = [
    '.....OHHHO......',
    '....OHHHHHO.....',
    '..OORRRRRRRO....',
    '.ORRROSSSSO.....',
    '....OOSSEEO.....',
    '....OOSSTTO.....',
    '....OOSSSO......',
    '...OOSSTSSO.....',
    '..OOSSTTSSOGGGO.',
    '..OOSSTTSSGGLLGO',
    '..OOTSSSSOGGGGO.',
    '...OOSSTSO......',
    '...OOKKKKO......',
    '...OOBBBBO......',
    '...OBBDBBBO.....',
    '...OBBOOBBO.....',
    '..OOBBO.OBBO....',
    '..OBBDO.ODBBO...',
    '..OBBO...OBBO...',
    '..OKKO...OKKO...',
    '.OKKKO...OKKKO..',
    '.OOOOO...OOOOO..'
  ];

  const HERO_RUN_1 = [
    '.....OHHHO......',
    '....OHHHHHO.....',
    '..OORRRRRRRO....',
    '.ORRROSSSSO.....',
    '....OOSSEEO.....',
    '....OOSSTTO.....',
    '....OOSSSO......',
    '...OOSSTSSO.....',
    '..OOSSTTSSOGGGO.',
    '..OOSSTTSSGGLLGO',
    '..OOTSSSSOGGGGO.',
    '...OOSSTSO......',
    '...OOKKKKO......',
    '..OOBBBBBBO.....',
    '.OOBBDOOBBBO....',
    '.OBBDO..OOBBO...',
    'OOBBO....OOBBO..',
    'OKKO......OBBDO.',
    'OKKKO......OKKO.',
    '.OOOO......OKKKO',
    '...........OOOOO',
    '................'
  ];

  const HERO_RUN_2 = [
    '.....OHHHO......',
    '....OHHHHHO.....',
    '.OOORRRRRRRO....',
    '..RRROSSSSO.....',
    '....OOSSEEO.....',
    '....OOSSTTO.....',
    '....OOSSSO......',
    '...OOSSTSSO.....',
    '..OOSSTTSSOGGGO.',
    '..OOSSTTSSGGLLGO',
    '..OOTSSSSOGGGGO.',
    '...OOSSTSO......',
    '...OOKKKKO......',
    '...OOBBBBO......',
    '...OOBDBBO......',
    '...OBBBBOO......',
    '..OOBBBO........',
    '..OBBDKBO.......',
    '..OKKKBBO.......',
    '..OOOOOKKO......',
    '......OKKKO.....',
    '......OOOOO.....'
  ];

  const HERO_AIM_UP = [
    '........OGLO....',
    '........OGGO....',
    '.....OHHOGGO....',
    '....OHHHOGSO....',
    '..OORRRRRRSO....',
    '.ORRROSSSSO.....',
    '....OOSSEEO.....',
    '....OOSSTTO.....',
    '...OOSSTSSO.....',
    '..OOSSTTSSSO....',
    '..OOTSSSSSO.....',
    '...OOSSTSO......',
    '...OOKKKKO......',
    '...OOBBBBO......',
    '...OBBDBBBO.....',
    '...OBBOOBBO.....',
    '..OOBBO.OBBO....',
    '..OBBDO.ODBBO...',
    '..OBBO...OBBO...',
    '..OKKO...OKKO...',
    '.OKKKO...OKKKO..',
    '.OOOOO...OOOOO..'
  ];

  // Iconic Contra mid-air tucked somersault ball (12x12 rotated every frame!)
  const HERO_ROLL = [
    '...OOOOOO...',
    '..OOBBBBOO..',
    '.OBBBBBBBBO.',
    'OBBDKKKSSSO.',
    'OBBOKKSSRRRO',
    'OBBOSSTTRRHO',
    'OBBOSSTTHHHO',
    'OBBDOSSSHHHO',
    '.OBBBOOSSOO.',
    '..OOBBBBOO..',
    '...OOOOOO...',
    '............'
  ];

  // Authentic Contra belly-down prone shooting sprite (22x10)
  const HERO_PRONE = [
    '..........OHHHO.......',
    '........OORRRRRO......',
    '.......ORRROSSSEO.....',
    '.OOOO..OOSSTSSSOOGGGO.',
    'OKKKBBBOOSSTTSSOGGLLGO',
    'OBBBBBBBKKSSSSSOGGGGO.',
    'OBBDDDDDBBBBBSSSO.....',
    '.OOOOOOOOOOOOOOOO.....',
    '......................',
    '......................'
  ];

  // Detailed 14x20 Enemy Foot Soldier (Red/Orange trooper)
  const ENEMY_PAL = {
    O: '#11141c', H: '#e05a2b', R: '#ff9f43', S: '#f0bc94', E: '#11151f',
    U: '#b8293d', D: '#781928', G: '#4d5b6e', L: '#c0cfe0', K: '#262026'
  };
  const ENEMY_RUN_1 = [
    '....OHHHHO....',
    '...OHRRRRHO...',
    '...OOSSEESO...',
    '...OOSSSSO....',
    '..OOUUUUUOO...',
    '.OGGUUUDUUO...',
    'OGLLUUUDUUO...',
    '.OOGUUUUUO....',
    '...OOKKKKO....',
    '..OOUUOUUOO...',
    '.OOUUDO.OUUO..',
    '.OUUDO...OUDO.',
    'OKKKO.....OKKO',
    'OOOO......OKKO',
    '..........OOOO'
  ];
  const ENEMY_RUN_2 = [
    '....OHHHHO....',
    '...OHRRRRHO...',
    '...OOSSEESO...',
    '...OOSSSSO....',
    '..OOUUUUUOO...',
    '.OGGUUUDUUO...',
    'OGLLUUUDUUO...',
    '.OOGUUUUUO....',
    '...OOKKKKO....',
    '...OOUUUOO....',
    '...OUDUUO.....',
    '..OOUUUOO.....',
    '..OKKOOKKO....',
    '..OKKOOKKO....',
    '..OOOOOOOO....'
  ];

  const FLASH_PAL = { O: '#fff', H: '#fff', R: '#fff', S: '#fff', E: '#fff', U: '#fff', D: '#fff', G: '#fff', L: '#fff', K: '#fff' };

  global.Arcade.rules.retro.contra = { WEAPONS, KONAMI, aimVector, makePlayerBullets, buildStage };

  global.Arcade.register('contra', api => {
    const stage = buildStage();
    const s = createScreen(api, {
      bgm: 'contra',
      buttons: [
        { label: '←', key: 'ArrowLeft', action: 'left' },
        { label: '↑', key: 'ArrowUp', action: 'up' },
        { label: '↓', key: 'ArrowDown', action: 'down' },
        { label: '→', key: 'ArrowRight', action: 'right' },
        { label: '射击 · J', key: 'j', kind: 'action', action: 'shoot' },
        { label: '跳跃 · K', key: 'k', kind: 'special', action: 'jump' }
      ],
      hint: 'WASD/方向键 移动与八向瞄准 · J/Z/空格 射击 · K/X 翻滚跳跃（↓+跳 下穿）· 秘籍 ↑↑↓↓←→←→'
    });

    const player = {
      x: 70, y: 300, w: 28, h: 44, vx: 0, vy: 0,
      facing: 1, onGround: true, prone: false, dropTimer: 0,
      weapon: 'N', lives: 3, invincible: 1.8, shootCd: 0, muzzleFlash: 0,
      aimX: 1, aimY: 0, anim: 0, rollAngle: 0, konamiUsed: false
    };

    let cameraX = 0;
    let score = 0;
    let nextExtraLife = 2000;
    let zone = 1;
    let bossActive = false;
    let konamiBuf = [];
    let kills = 0;

    const bullets = [];
    const enemyBullets = [];
    const capsules = [];
    const pickups = [];
    const enemies = stage.enemySpawns.map((e, idx) => ({
      id: idx, x: e.x, y: e.y, w: e.type === 'turret' ? 32 : 28, h: e.type === 'turret' ? 32 : 44,
      type: e.type, hp: e.hp, maxHp: e.hp, alive: true, active: false,
      vx: e.type === 'runner' ? -118 : 0, vy: 0, facing: -1, shootTimer: 0.9 + (idx % 3) * 0.35, hitFlash: 0, anim: 0
    }));

    const boss = {
      x: 3390, y: 112, w: 150, h: 232,
      turrets: [
        { x: 3394, y: 158, w: 34, h: 28, hp: 16, maxHp: 16, cd: 1.1, flash: 0 },
        { x: 3394, y: 234, w: 34, h: 28, hp: 16, maxHp: 16, cd: 1.6, flash: 0 }
      ],
      core: { x: 3424, y: 274, w: 42, h: 46, hp: 42, maxHp: 42, cd: 2.0, flash: 0 },
      defeated: false
    };

    s.banner.show('STAGE 1 · 热带丛林', '红蓝铁血战士出击！击落飞行武器胶囊换散弹 S', 2.0, '#ff6e59');

    function addScore(pts, fx, fy) {
      score += pts;
      api.score(score);
      if (fx !== undefined) s.particles.text(fx, fy, '+' + pts, '#ffe56b');
      if (score >= nextExtraLife) {
        nextExtraLife += 3000;
        player.lives++;
        s.audio.play('powerup');
        s.particles.text(player.x + 14, player.y - 12, '1UP!', '#8cff8c');
      }
    }

    function tryFire() {
      if (player.shootCd > 0) return;
      const wDef = WEAPONS[player.weapon] || WEAPONS.N;
      const muzzleX = player.x + (player.facing > 0 ? player.w + 4 : -6);
      const muzzleY = player.prone ? player.y + 30 : player.aimY < 0 ? player.y + 4 : player.y + 18;
      bullets.push(...makePlayerBullets(muzzleX, muzzleY, { dx: player.aimX, dy: player.aimY }, player.weapon));
      player.shootCd = wDef.cooldown;
      player.muzzleFlash = 0.06;
      s.audio.play(player.weapon === 'S' ? 'spread' : player.weapon === 'L' ? 'laser' : 'shoot');
    }

    function tryJump() {
      if (!player.onGround) return;
      if (s.held('ArrowDown', 's')) {
        const current = stage.platforms.find(p => !p.exploded && p.thin && Math.abs((player.y + player.h) - p.y) <= 5 && player.x + player.w > p.x && player.x < p.x + p.w);
        if (current) {
          player.dropTimer = 0.24;
          player.y += 6;
          player.onGround = false;
          return;
        }
      }
      player.vy = JUMP_VY;
      player.onGround = false;
      player.prone = false;
      player.rollAngle = 0;
      s.audio.play('jump');
    }

    function hurtPlayer() {
      if (player.invincible > 0) return;
      player.lives--;
      s.audio.play('hurt');
      s.shake.trigger(7, 0.24);
      s.particles.burst(api, player.x + 14, player.y + 20, 18, ['#ff6347', '#ffd166', '#ffffff'], 195);
      if (player.lives <= 0) {
        api.end('战士倒在了战场上！再次突击摧毁红隼要塞。', score);
        return;
      }
      player.weapon = 'N';
      player.invincible = 2.4;
      const safe = stage.platforms.find(p => !p.exploded && !p.thin && p.x + p.w > cameraX + 60 && p.x < cameraX + 420) || stage.platforms[0];
      player.x = clamp(Math.max(cameraX + 48, safe.x + 24), safe.x + 12, safe.x + safe.w - 36);
      player.y = safe.y - player.h - 24;
      player.vx = 0;
      player.vy = 0;
    }

    s.onPress(key => {
      if (!player.konamiUsed && KONAMI.includes(key)) {
        konamiBuf.push(key);
        if (konamiBuf.length > KONAMI.length) konamiBuf.shift();
        if (konamiBuf.length === KONAMI.length && konamiBuf.every((k, i) => k === KONAMI[i])) {
          player.konamiUsed = true;
          player.lives = Math.max(player.lives, 30);
          s.audio.play('powerup');
          s.banner.show('秘籍生效 · 30 命！', '上上下下左右左右 · 经典魂斗罗回归', 2.2, '#7ef7a5');
        }
      }
      if (key === 'k' || key === 'x') tryJump();
      if (key === 'j' || key === 'z' || key === ' ') tryFire();
    });

    function drawBackground(ctx, elapsed) {
      const sky = ctx.createLinearGradient(0, 0, 0, H);
      if (cameraX < 1150) {
        sky.addColorStop(0, '#07142b'); sky.addColorStop(0.6, '#0d2b45'); sky.addColorStop(1, '#123e4a');
      } else if (cameraX < 2250) {
        sky.addColorStop(0, '#18102c'); sky.addColorStop(1, '#3b2247');
      } else {
        sky.addColorStop(0, '#160d18'); sky.addColorStop(1, '#341621');
      }
      ctx.fillStyle = sky;
      ctx.fillRect(0, 0, W, H);

      // Distant jagged mountains
      ctx.fillStyle = cameraX < 2250 ? '#0d2136' : '#24121c';
      for (let i = 0; i < 12; i++) {
        const mx = Math.round(i * 190 - (cameraX * 0.2) % 190) - 60;
        ctx.beginPath();
        ctx.moveTo(mx, H);
        ctx.lineTo(mx + 95, 145 + (i % 3) * 28);
        ctx.lineTo(mx + 190, H);
        ctx.closePath();
        ctx.fill();
      }

      // Iconic Stage 1 Jungle Canopy & Palm Trees
      if (cameraX < 2350) {
        for (let i = 0; i < 16; i++) {
          const tx = Math.round(i * 120 - (cameraX * 0.45) % 120) - 30;
          ctx.fillStyle = '#0e332c';
          ctx.fillRect(tx + 12, 160 + (i % 2) * 22, 18, 220);
          ctx.fillStyle = '#155442';
          ctx.beginPath(); ctx.arc(tx + 21, 158 + (i % 2) * 22, 34, 0, Math.PI * 2); ctx.fill();
          ctx.fillStyle = '#1f7a58';
          ctx.beginPath(); ctx.arc(tx + 16, 150 + (i % 2) * 22, 22, 0, Math.PI * 2); ctx.fill();
        }
        // Waterfall behind bridge zone!
        const wx = Math.round(1450 - cameraX * 0.7);
        if (wx > -140 && wx < W + 80) {
          ctx.fillStyle = '#257bb8';
          ctx.fillRect(wx, 85, 92, 310);
          ctx.fillStyle = '#6ad4ff';
          for (let wy = 90 + Math.round((elapsed * 160) % 28); wy < 385; wy += 28) {
            ctx.fillRect(wx + 12, wy, 14, 14);
            ctx.fillRect(wx + 44, wy + 8, 18, 12);
            ctx.fillRect(wx + 70, wy - 4, 10, 14);
          }
        }
      } else {
        // Steel fortress background girders
        ctx.fillStyle = '#2a1c28';
        for (let i = 0; i < 12; i++) {
          const fx = Math.round(i * 110 - (cameraX * 0.45) % 110);
          ctx.fillRect(fx, 80, 26, 300);
          ctx.fillStyle = '#402c3d';
          ctx.fillRect(fx + 5, 96, 6, 260);
          ctx.fillStyle = '#2a1c28';
        }
      }

      // Shimmering river below
      ctx.fillStyle = '#134c7d';
      ctx.fillRect(0, 384, W, 36);
      ctx.fillStyle = '#4cb8f0';
      for (let x = -((elapsed * 54 + cameraX * 0.8) % 44); x < W; x += 44) {
        ctx.fillRect(Math.round(x), 392, 22, 3);
        ctx.fillRect(Math.round(x + 16), 405, 18, 3);
      }
    }

    s.frame((dt, elapsed) => {
      player.shootCd = Math.max(0, player.shootCd - dt);
      player.muzzleFlash = Math.max(0, player.muzzleFlash - dt);
      player.invincible = Math.max(0, player.invincible - dt);
      player.dropTimer = Math.max(0, player.dropTimer - dt);

      const left = s.held('ArrowLeft', 'a');
      const right = s.held('ArrowRight', 'd');
      const up = s.held('ArrowUp', 'w');
      const down = s.held('ArrowDown', 's');

      if (right && !left) player.facing = 1;
      else if (left && !right) player.facing = -1;

      const aim = aimVector(player.facing, left, right, up, down, player.onGround);
      player.aimX = aim.dx;
      player.aimY = aim.dy;
      player.prone = aim.prone;

      player.vx = player.prone ? 0 : ((right ? 1 : 0) - (left ? 1 : 0)) * MOVE_SPEED;
      if (Math.abs(player.vx) > 10 && player.onGround) player.anim += dt * 11;
      if (!player.onGround) player.rollAngle += dt * 15 * player.facing;

      if (s.held('j', 'z', ' ')) tryFire();

      const prevBottom = player.y + player.h;
      player.x = clamp(player.x + player.vx * dt, cameraX + 8, WORLD_W - 180);
      player.vy = Math.min(720, player.vy + GRAVITY * dt);
      player.y += player.vy * dt;
      player.onGround = false;

      // Exploding bridge chain (triggers gently behind player once stepped on!)
      for (const p of stage.platforms) {
        if (p.kind === 'bridge' && !p.exploded) {
          if (p.fuse < 0 && player.x > p.x + p.w * 0.72) p.fuse = 0.65;
          if (p.fuse >= 0) {
            p.fuse -= dt;
            if (p.fuse <= 0) {
              p.exploded = true;
              s.audio.play('explosion');
              s.shake.trigger(6, 0.22);
              s.particles.burst(api, p.x + p.w / 2, p.y + 8, 18, ['#ff6b35', '#ffe066', '#ff3b5c', '#ffffff'], 210);
            }
          }
        }
      }

      for (const p of stage.platforms) {
        if (p.exploded) continue;
        if (p.thin && player.dropTimer > 0) continue;
        if (player.x + player.w - 4 > p.x && player.x + 4 < p.x + p.w) {
          if (player.vy >= 0 && prevBottom <= p.y + 8 && player.y + player.h >= p.y) {
            player.y = p.y - player.h;
            player.vy = 0;
            player.onGround = true;
            break;
          }
        }
      }

      if (player.y > H + 16) {
        hurtPlayer();
        if (player.lives <= 0) return;
      }

      cameraX = Math.max(cameraX, clamp(player.x - W * 0.34, 0, WORLD_W - W));

      if (zone === 1 && cameraX >= 1160) {
        zone = 2;
        s.banner.show('STAGE 2 · 爆破钢桥', '桥面即将连锁爆破，全速向前冲锋！', 1.8, '#ffb74d');
      } else if (zone === 2 && cameraX >= 2350) {
        zone = 3;
        s.banner.show('STAGE 3 · 红隼要塞', '逼近敌军核心大门，准备决战！', 1.8, '#ff5c72');
      }
      if (!bossActive && cameraX >= 2820) {
        bossActive = true;
        s.audio.play('boss');
        s.banner.show('⚠ BOSS · 红隼要塞核心', '摧毁双炮台与红色反应堆！', 2.0, '#ff4757');
      }

      for (const c of stage.capsules) {
        if (!c.spawned && player.x >= c.triggerX) {
          c.spawned = true;
          capsules.push({ x: cameraX - 24, y: 108, baseY: 108, vx: 135, weapon: c.weapon, t: 0, alive: true });
        }
      }

      for (let i = capsules.length - 1; i >= 0; i--) {
        const c = capsules[i];
        c.t += dt;
        c.x += c.vx * dt;
        c.y = c.baseY + Math.sin(c.t * 4.2) * 34;
        if (!c.alive || c.x > cameraX + W + 60) capsules.splice(i, 1);
      }

      for (let i = pickups.length - 1; i >= 0; i--) {
        const pk = pickups[i];
        pk.vy = Math.min(540, pk.vy + 900 * dt);
        const oldB = pk.y + 24;
        pk.x += pk.vx * dt;
        pk.y += pk.vy * dt;
        for (const p of stage.platforms) {
          if (p.exploded) continue;
          if (pk.x + 24 > p.x && pk.x < p.x + p.w && pk.vy >= 0 && oldB <= p.y + 8 && pk.y + 24 >= p.y) {
            pk.y = p.y - 24;
            pk.vy = 0;
            pk.vx = 0;
          }
        }
        if (overlap(player, { x: pk.x, y: pk.y, w: 26, h: 24 })) {
          player.weapon = pk.weapon;
          s.audio.play('powerup');
          addScore(150, pk.x + 12, pk.y - 6);
          s.particles.text(player.x + 14, player.y - 18, WEAPONS[pk.weapon].name + '!', WEAPONS[pk.weapon].color, 1.0);
          pickups.splice(i, 1);
        } else if (pk.y > H + 30) {
          pickups.splice(i, 1);
        }
      }

      for (let i = bullets.length - 1; i >= 0; i--) {
        const b = bullets[i];
        b.x += b.vx * dt;
        b.y += b.vy * dt;
        b.life -= dt;
        if (b.life <= 0 || b.x < cameraX - 20 || b.x > cameraX + W + 20 || b.y < -20 || b.y > H + 20) {
          bullets.splice(i, 1);
          continue;
        }
        const bBox = { x: b.x - b.size / 2, y: b.y - b.size / 2, w: b.size, h: b.size };

        let consumed = false;
        for (const c of capsules) {
          if (c.alive && overlap(bBox, { x: c.x, y: c.y, w: 34, h: 20 })) {
            c.alive = false;
            pickups.push({ x: c.x + 4, y: c.y, vx: 65, vy: -220, weapon: c.weapon });
            s.audio.play('pickup');
            s.particles.burst(api, c.x + 17, c.y + 10, 10, ['#ff7070', '#ffe56b', '#ffffff'], 120);
            if (!b.pierce) { consumed = true; break; }
          }
        }
        if (consumed) { bullets.splice(i, 1); continue; }

        for (const e of enemies) {
          if (!e.alive || !e.active) continue;
          if (overlap(bBox, e)) {
            e.hp -= b.damage;
            e.hitFlash = 0.1;
            if (e.hp <= 0) {
              e.alive = false;
              kills++;
              s.audio.play('explosion');
              s.particles.burst(api, e.x + e.w / 2, e.y + e.h / 2, 14, ['#ff9f43', '#ff5252', '#ffe56b'], 175);
              addScore(e.type === 'turret' ? 200 : 120, e.x + 14, e.y);
            } else {
              s.audio.play('hit');
            }
            if (!b.pierce) { consumed = true; break; }
          }
        }
        if (consumed) { bullets.splice(i, 1); continue; }

        if (bossActive && !boss.defeated) {
          for (const t of boss.turrets) {
            if (t.hp > 0 && overlap(bBox, t)) {
              t.hp -= b.damage;
              t.flash = 0.08;
              s.audio.play(t.hp <= 0 ? 'explosion' : 'hit');
              if (t.hp <= 0) {
                s.shake.trigger(6, 0.25);
                s.particles.burst(api, t.x + 17, t.y + 14, 18, ['#ff6b6b', '#ffd166', '#ffffff'], 200);
                addScore(350, t.x + 17, t.y);
              }
              if (!b.pierce) { consumed = true; break; }
            }
          }
          if (!consumed && boss.core.hp > 0 && overlap(bBox, boss.core)) {
            boss.core.hp -= b.damage;
            boss.core.flash = 0.08;
            s.audio.play('hit');
            if (boss.core.hp <= 0) {
              boss.defeated = true;
              s.audio.play('clear');
              s.shake.trigger(10, 0.5);
              s.particles.burst(api, boss.core.x + 21, boss.core.y + 23, 38, ['#ff4757', '#ffa502', '#70f3ff', '#ffffff'], 260);
              addScore(1000, boss.core.x, boss.core.y - 10);
              api.end('红隼要塞已摧毁！完美通关魂斗罗铁血突击！', score);
              return;
            }
            if (!b.pierce) consumed = true;
          }
          if (consumed) { bullets.splice(i, 1); continue; }
        }
      }

      const playerHitbox = player.prone
        ? { x: player.x + 2, y: player.y + 24, w: player.w - 4, h: player.h - 24 }
        : !player.onGround
          ? { x: player.x + 4, y: player.y + 10, w: 20, h: 22 }
          : { x: player.x + 4, y: player.y + 4, w: player.w - 8, h: player.h - 6 };

      for (const e of enemies) {
        if (!e.alive) continue;
        if (!e.active && e.x <= cameraX + W + 40) e.active = true;
        if (!e.active) continue;
        e.hitFlash = Math.max(0, e.hitFlash - dt);
        e.facing = player.x < e.x ? -1 : 1;

        if (e.type === 'runner') {
          e.anim += dt * 9;
          e.x += e.vx * dt;
          e.vy = Math.min(600, e.vy + GRAVITY * dt);
          const prevB = e.y + e.h;
          e.y += e.vy * dt;
          for (const p of stage.platforms) {
            if (p.exploded) continue;
            if (e.x + e.w > p.x && e.x < p.x + p.w && e.vy >= 0 && prevB <= p.y + 8 && e.y + e.h >= p.y) {
              e.y = p.y - e.h;
              e.vy = 0;
            }
          }
          if (e.x < cameraX - 50 || e.y > H + 40) e.alive = false;
        } else {
          e.shootTimer -= dt;
          if (e.shootTimer <= 0 && e.x > cameraX && e.x < cameraX + W) {
            e.shootTimer = e.type === 'turret' ? 1.55 : 1.85;
            const ang = Math.atan2((player.y + 18) - (e.y + 16), (player.x + 14) - (e.x + 14));
            const spd = e.type === 'turret' ? 215 : 195;
            enemyBullets.push({ x: e.x + 14, y: e.y + 16, vx: Math.cos(ang) * spd, vy: Math.sin(ang) * spd, r: 4 });
          }
        }

        if (e.alive && overlap(playerHitbox, e)) {
          hurtPlayer();
          if (player.lives <= 0) return;
        }
      }

      if (bossActive && !boss.defeated) {
        for (const t of boss.turrets) {
          t.flash = Math.max(0, t.flash - dt);
          if (t.hp <= 0) continue;
          t.cd -= dt;
          if (t.cd <= 0) {
            t.cd = 1.65;
            const ang = Math.atan2((player.y + 18) - (t.y + 14), (player.x + 14) - t.x);
            enemyBullets.push({ x: t.x, y: t.y + 14, vx: Math.cos(ang) * 210, vy: Math.sin(ang) * 210, r: 5 });
          }
        }
        boss.core.flash = Math.max(0, boss.core.flash - dt);
        boss.core.cd -= dt;
        if (boss.core.cd <= 0) {
          boss.core.cd = 2.1;
          for (const spread of [-0.24, 0, 0.24]) {
            const ang = Math.PI + spread;
            enemyBullets.push({ x: boss.core.x, y: boss.core.y + 22, vx: Math.cos(ang) * 225, vy: Math.sin(ang) * 225, r: 5 });
          }
        }
      }

      for (let i = enemyBullets.length - 1; i >= 0; i--) {
        const eb = enemyBullets[i];
        eb.x += eb.vx * dt;
        eb.y += eb.vy * dt;
        if (eb.x < cameraX - 20 || eb.x > cameraX + W + 20 || eb.y < -20 || eb.y > H + 20) {
          enemyBullets.splice(i, 1);
          continue;
        }
        if (overlap(playerHitbox, { x: eb.x - eb.r, y: eb.y - eb.r, w: eb.r * 2, h: eb.r * 2 })) {
          enemyBullets.splice(i, 1);
          hurtPlayer();
          if (player.lives <= 0) return;
        }
      }

      // ==================== RENDER ====================
      const ctx = s.ctx;
      const sh = s.shake.offset(elapsed);
      ctx.save();
      ctx.translate(sh.x, sh.y);
      drawBackground(ctx, elapsed);

      // Detailed pixel-tiled platforms
      for (const p of stage.platforms) {
        if (p.exploded) continue;
        const sx = Math.round(p.x - cameraX);
        if (sx + p.w < -20 || sx > W + 20) continue;
        if (p.kind === 'jungle') {
          ctx.fillStyle = '#4a2b1c'; ctx.fillRect(sx, p.y, p.w, p.h);
          for (let rx = 0; rx < p.w - 4; rx += 24) {
            const w1 = Math.min(20, p.w - rx - 2);
            if (w1 > 0) { ctx.fillStyle = '#633a25'; ctx.fillRect(sx + rx + 2, p.y + 14, w1, 14); }
            const w2 = Math.min(20, p.w - rx - 10);
            if (w2 > 0) { ctx.fillStyle = '#382014'; ctx.fillRect(sx + rx + 10, p.y + 32, w2, 14); }
          }
          ctx.fillStyle = '#259e4b'; ctx.fillRect(sx, p.y, p.w, 12);
          ctx.fillStyle = '#64eb84'; ctx.fillRect(sx, p.y, p.w, 4);
        } else if (p.kind === 'bridge') {
          const blinking = p.fuse >= 0 && Math.floor(elapsed * 18) % 2 === 0;
          ctx.fillStyle = blinking ? '#ff5722' : '#7a3f22'; ctx.fillRect(sx, p.y, p.w, p.h);
          ctx.fillStyle = blinking ? '#ffe066' : '#c98849';
          for (let bx = 0; bx < p.w; bx += 20) ctx.fillRect(sx + bx + 2, p.y + 3, 15, 6);
          ctx.fillStyle = '#2a2224'; ctx.fillRect(sx, p.y + p.h - 4, p.w, 4);
        } else if (p.kind === 'fortress') {
          ctx.fillStyle = '#2a303d'; ctx.fillRect(sx, p.y, p.w, p.h);
          ctx.fillStyle = '#5c6a82'; ctx.fillRect(sx, p.y, p.w, 8);
          for (let fx = 0; fx < p.w; fx += 32) {
            ctx.fillStyle = '#3b4557'; ctx.fillRect(sx + fx + 3, p.y + 14, 26, 20);
            ctx.fillStyle = '#7b8aa6'; ctx.fillRect(sx + fx + 5, p.y + 16, 4, 4);
          }
        } else {
          ctx.fillStyle = p.kind === 'steel' ? '#4e5d73' : '#257d46'; ctx.fillRect(sx, p.y, p.w, p.h);
          ctx.fillStyle = p.kind === 'steel' ? '#9bb0cc' : '#6ee892'; ctx.fillRect(sx, p.y, p.w, 5);
          ctx.fillStyle = '#1b2430'; ctx.fillRect(sx, p.y + p.h - 3, p.w, 3);
        }
      }

      // Boss Fortress Gate
      if (boss.x - cameraX < W + 40) {
        const bx = Math.round(boss.x - cameraX);
        ctx.fillStyle = '#363c4b'; ctx.fillRect(bx, boss.y, boss.w, boss.h);
        ctx.fillStyle = '#5b667d'; ctx.fillRect(bx, boss.y, 16, boss.h);
        ctx.fillStyle = '#1d212b'; ctx.fillRect(bx + 22, boss.y + 18, boss.w - 30, boss.h - 36);
        for (const t of boss.turrets) {
          const tx = Math.round(t.x - cameraX);
          if (t.hp <= 0) { ctx.fillStyle = '#14171f'; ctx.fillRect(tx, t.y, t.w, t.h); continue; }
          ctx.fillStyle = t.flash > 0 ? '#ffffff' : '#7f91ad'; ctx.fillRect(tx, t.y, t.w, t.h);
          ctx.fillStyle = '#394357'; ctx.fillRect(tx + 4, t.y + 4, t.w - 8, t.h - 8);
          ctx.fillStyle = '#ff5252'; ctx.fillRect(tx - 8, t.y + 10, 12, 8);
        }
        const pulse = Math.sin(elapsed * 8) * 0.5 + 0.5;
        const cx = Math.round(boss.core.x - cameraX);
        ctx.fillStyle = boss.core.flash > 0 ? '#ffffff' : (pulse > 0.5 ? '#ff2e4c' : '#a8182e');
        ctx.fillRect(cx, boss.core.y, boss.core.w, boss.core.h);
        ctx.fillStyle = '#ffd166'; ctx.fillRect(cx + 10, boss.core.y + 12, 22, 22);
        ctx.fillStyle = '#ffffff'; ctx.fillRect(cx + 15, boss.core.y + 17, 8, 8);
      }

      // Winged Weapon Capsules
      for (const c of capsules) {
        const cx = Math.round(c.x - cameraX), cy = Math.round(c.y);
        ctx.fillStyle = '#9aa8bd'; ctx.fillRect(cx, cy + 2, 34, 16);
        ctx.fillStyle = '#e03131'; ctx.fillRect(cx + 4, cy, 26, 20);
        ctx.fillStyle = '#ffe066'; ctx.fillRect(cx + 7, cy + 3, 20, 14);
        ctx.fillStyle = '#181a24'; ctx.font = 'bold 12px monospace'; ctx.fillText(c.weapon, cx + 13, cy + 14);
      }

      // Falcon Weapon Badges
      for (const pk of pickups) {
        const px = Math.round(pk.x - cameraX), py = Math.round(pk.y);
        ctx.fillStyle = '#9aa8bd'; ctx.fillRect(px, py + 2, 26, 20);
        ctx.fillStyle = '#d92b2b'; ctx.fillRect(px + 2, py, 22, 24);
        ctx.fillStyle = WEAPONS[pk.weapon].color; ctx.fillRect(px + 4, py + 2, 18, 20);
        ctx.fillStyle = '#12151f'; ctx.font = 'bold 14px monospace'; ctx.fillText(pk.weapon, px + 8, py + 17);
      }

      // Detailed Enemies
      for (const e of enemies) {
        if (!e.alive || !e.active) continue;
        const ex = Math.round(e.x - cameraX);
        if (ex < -40 || ex > W + 40) continue;
        if (e.type === 'turret') {
          ctx.fillStyle = e.hitFlash > 0 ? '#ffffff' : '#65758f';
          ctx.fillRect(ex, e.y, e.w, e.h);
          ctx.fillStyle = '#3c4759'; ctx.fillRect(ex + 4, e.y + 4, e.w - 8, e.h - 8);
          ctx.fillStyle = '#ff4757'; ctx.fillRect(ex + 9, e.y + 9, 14, 14);
          const ang = Math.atan2((player.y + 18) - (e.y + 16), (player.x + 14) - (e.x + 16));
          ctx.strokeStyle = '#d8e3f2'; ctx.lineWidth = 4;
          ctx.beginPath(); ctx.moveTo(ex + 16, e.y + 16); ctx.lineTo(ex + 16 + Math.cos(ang) * 18, e.y + 16 + Math.sin(ang) * 18); ctx.stroke();
        } else {
          const pal = e.hitFlash > 0 ? FLASH_PAL : ENEMY_PAL;
          const sprite = (e.type === 'runner' && Math.floor(e.anim) % 2 === 0) ? ENEMY_RUN_1 : ENEMY_RUN_2;
          drawSprite(ctx, sprite, pal, ex, e.y + 14, 2, e.facing > 0);
        }
      }

      // High-Detail Muscular Contra Commando!
      if (player.invincible <= 0 || Math.floor(elapsed * 18) % 2 === 0) {
        const px = Math.round(player.x - cameraX);
        if (!player.onGround) {
          // Iconic Contra spinning mid-air somersault ball!
          drawSpriteRotated(ctx, HERO_ROLL, HERO_PAL, px + 14, player.y + 22, 2.2, player.rollAngle);
        } else if (player.prone) {
          drawSprite(ctx, HERO_PRONE, HERO_PAL, px - 8, player.y + 24, 2, player.facing < 0);
        } else if (player.aimY < -0.8) {
          drawSprite(ctx, HERO_AIM_UP, HERO_PAL, px - 2, player.y, 2, player.facing < 0);
        } else if (Math.abs(player.vx) > 10) {
          const runSprite = Math.floor(player.anim) % 2 === 0 ? HERO_RUN_1 : HERO_RUN_2;
          drawSprite(ctx, runSprite, HERO_PAL, px - 2, player.y, 2, player.facing < 0);
        } else {
          drawSprite(ctx, HERO_STAND, HERO_PAL, px - 2, player.y, 2, player.facing < 0);
        }

        // Diagonal / dynamic rifle barrel + bright muzzle flash!
        if (player.onGround && !player.prone && Math.abs(player.aimY) > 0.2 && Math.abs(player.aimY) < 0.85) {
          const gx = px + 14, gy = player.y + 18;
          ctx.strokeStyle = '#d4e2f4'; ctx.lineWidth = 4;
          ctx.beginPath(); ctx.moveTo(gx, gy); ctx.lineTo(gx + player.aimX * 20, gy + player.aimY * 20); ctx.stroke();
        }
        if (player.muzzleFlash > 0) {
          const fx = px + 14 + player.aimX * 22;
          const fy = (player.prone ? player.y + 30 : player.y + 18) + player.aimY * 20;
          ctx.fillStyle = '#fff5a6';
          ctx.beginPath(); ctx.arc(fx, fy, 6, 0, Math.PI * 2); ctx.fill();
        }
      }

      // Glowing bullets
      for (const b of bullets) {
        const bx = Math.round(b.x - cameraX), by = Math.round(b.y);
        ctx.fillStyle = b.color;
        ctx.fillRect(bx - b.size / 2, by - b.size / 2, b.size, b.size);
        ctx.fillStyle = '#ffffff';
        ctx.fillRect(bx - 1, by - 1, 2, 2);
      }
      for (const eb of enemyBullets) {
        ctx.fillStyle = '#ff4757';
        ctx.beginPath(); ctx.arc(Math.round(eb.x - cameraX), Math.round(eb.y), eb.r, 0, Math.PI * 2); ctx.fill();
        ctx.fillStyle = '#fff2a6';
        ctx.fillRect(Math.round(eb.x - cameraX) - 1, Math.round(eb.y) - 1, 2, 2);
      }

      s.particles.draw(ctx, cameraX, 0);
      drawScanlines(ctx);
      ctx.restore();

      // Top HUD
      ctx.fillStyle = 'rgba(10, 14, 24, 0.78)';
      ctx.fillRect(10, 10, 336, 30);
      ctx.fillStyle = '#ffdf70';
      ctx.font = 'bold 13px ui-monospace, Menlo, "PingFang SC", sans-serif';
      ctx.fillText(`命 ${player.lives}  武器 [${player.weapon}] ${WEAPONS[player.weapon].name}  区域 ${zone}/3`, 20, 29);

      if (bossActive && !boss.defeated) {
        ctx.fillStyle = '#ff6e7a';
        ctx.font = 'bold 12px "PingFang SC", sans-serif';
        ctx.fillText('红隼核心', W - 216, 22);
        drawBar(ctx, W - 156, 12, 144, 14, boss.core.hp / boss.core.maxHp, '#ff4757');
      } else {
        drawBar(ctx, W - 166, 16, 152, 10, player.x / (WORLD_W - 200), '#5ee07e');
      }

      s.banner.draw(ctx);
      api.status(`区域 ${zone}/3 · 生命 ${player.lives} · 武器 ${WEAPONS[player.weapon].name} · 击破 ${kills}`);
    });

    return {
      getState: () => ({
        player: { x: Math.round(player.x), y: Math.round(player.y), vx: Math.round(player.vx), vy: Math.round(player.vy), facing: player.facing, prone: player.prone, weapon: player.weapon, lives: player.lives, onGround: player.onGround, konamiUsed: player.konamiUsed },
        cameraX: Math.round(cameraX), zone, score, kills, bossActive,
        bossCoreHp: boss.core.hp, bossDefeated: boss.defeated,
        bullets: bullets.length, enemyBullets: enemyBullets.length,
        pickups: pickups.map(p => ({ x: Math.round(p.x), y: Math.round(p.y), weapon: p.weapon })),
        aliveEnemies: enemies.filter(e => e.alive).length
      })
    };
  });
})(typeof window !== 'undefined' ? window : globalThis);
