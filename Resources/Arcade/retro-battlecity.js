(function (global) {
  'use strict';
  const { W, H, overlap, drawSprite, drawScanlines, createScreen } = global.RetroCore;

  const GRID = 26;
  const TILE = 15;
  const BOARD_X = 76;
  const BOARD_Y = 15;
  const BOARD_SIZE = GRID * TILE;
  const TANK_SIZE = 26;

  const DIRS = { up: [0, -1], down: [0, 1], left: [-1, 0], right: [1, 0] };

  function makeStageGrid(stageIdx) {
    const g = Array.from({ length: GRID }, () => Array(GRID).fill(0));
    const fill = (x, y, w, h, v) => {
      for (let r = y; r < y + h; r++) for (let c = x; c < x + w; c++) {
        if (r >= 0 && r < GRID && c >= 0 && c < GRID) g[r][c] = v;
      }
    };

    if (stageIdx === 0) {
      for (const cx of [2, 6, 10, 14, 18, 22]) fill(cx, 3, 2, 7, 1);
      fill(11, 11, 4, 2, 2);
      for (const cx of [2, 6, 18, 22]) fill(cx, 14, 2, 7, 1);
      fill(10, 15, 2, 4, 1);
      fill(14, 15, 2, 4, 1);
      fill(6, 11, 2, 2, 4);
      fill(18, 11, 2, 2, 4);
    } else if (stageIdx === 1) {
      fill(3, 8, 6, 2, 3);
      fill(17, 8, 6, 2, 3);
      fill(11, 6, 4, 4, 4);
      fill(4, 3, 2, 4, 2);
      fill(20, 3, 2, 4, 2);
      for (const cx of [3, 9, 15, 21]) fill(cx, 13, 2, 6, 1);
      fill(11, 14, 4, 2, 2);
      fill(6, 19, 4, 2, 1);
      fill(16, 19, 4, 2, 1);
    } else {
      fill(2, 4, 4, 2, 2);
      fill(20, 4, 4, 2, 2);
      fill(10, 4, 6, 2, 1);
      fill(4, 9, 18, 2, 5);
      fill(2, 12, 3, 5, 4);
      fill(21, 12, 3, 5, 4);
      fill(8, 12, 2, 6, 1);
      fill(16, 12, 2, 6, 1);
      fill(11, 13, 4, 2, 2);
      fill(6, 19, 2, 3, 1);
      fill(18, 19, 2, 3, 1);
    }

    fill(0, 0, 3, 3, 0);
    fill(11, 0, 4, 3, 0);
    fill(23, 0, 3, 3, 0);
    fill(8, 23, 3, 3, 0);

    fill(11, 23, 4, 3, 1);
    fill(12, 24, 2, 2, 9);
    return g;
  }

  function fortifyEagle(grid, tileType) {
    const ring = [[11, 23], [12, 23], [13, 23], [14, 23], [11, 24], [14, 24], [11, 25], [14, 25]];
    for (const [c, r] of ring) grid[r][c] = tileType;
  }

  function tankBlocked(grid, x, y) {
    if (x < 0 || y < 0 || x + TANK_SIZE > BOARD_SIZE || y + TANK_SIZE > BOARD_SIZE) return true;
    const minC = Math.floor(x / TILE), maxC = Math.floor((x + TANK_SIZE - 1) / TILE);
    const minR = Math.floor(y / TILE), maxR = Math.floor((y + TANK_SIZE - 1) / TILE);
    for (let r = minR; r <= maxR; r++) {
      for (let c = minC; c <= maxC; c++) {
        const t = grid[r]?.[c];
        if (t === 1 || t === 2 || t === 3 || t === 9) return true;
      }
    }
    return false;
  }

  function resolveShellTileHit(grid, bx, by, powerLevel, friendly) {
    const c = Math.floor(bx / TILE), r = Math.floor(by / TILE);
    if (r < 0 || r >= GRID || c < 0 || c >= GRID) return { stop: true, eagleHit: false, destroyed: 0 };
    const t = grid[r][c];
    if (t === 1) { grid[r][c] = 0; return { stop: true, eagleHit: false, destroyed: 1 }; }
    if (t === 2) {
      if (powerLevel >= 3) { grid[r][c] = 0; return { stop: true, eagleHit: false, destroyed: 1 }; }
      return { stop: true, eagleHit: false, destroyed: 0 };
    }
    if (t === 9) return { stop: true, eagleHit: !friendly, destroyed: 0 };
    return { stop: false, eagleHit: false, destroyed: 0 };
  }

  // Iconic FC Golden Eagle Base (15x15 pixel art!)
  const EAGLE_ALIVE = [
    '......YYY......',
    '.....YYYYY.....',
    '.YY...YYY...YY.',
    'YYYY.YGGGY.YYYY',
    'YYYYYYGGGYYYYYY',
    '.YYYYYGGGYVYYY.',
    '..YYYYGGGYYYY..',
    '...YYYYYYYYY...',
    '....YYGGGYY....',
    '...YYYGGGYYY...',
    '..YYYYGGGYYYY..',
    '..YYY.YYY.YYY..',
    '.....YYYYY.....',
    '....YY...YY....',
    '...............'
  ];
  const EAGLE_PAL = { Y: '#ffd659', G: '#c97b18', V: '#fff3a8' };

  const POWERUPS = ['star', 'bomb', 'clock', 'helmet', 'shovel'];
  const POWERUP_LABELS = { star: '⭐ 火力升级', bomb: '💣 全体爆破', clock: '⏱️ 敌军冻结', helmet: '🛡️ 无敌护盾', shovel: '🔧 钢板加固' };
  const STAGE_QUEUES = [
    ['basic', 'basic', 'scout', 'basic', 'basic', 'scout', 'basic', 'rapid', 'basic', 'scout'],
    ['basic', 'scout', 'rapid', 'basic', 'heavy', 'scout', 'rapid', 'basic', 'heavy', 'scout', 'rapid', 'basic'],
    ['scout', 'rapid', 'heavy', 'basic', 'heavy', 'scout', 'rapid', 'heavy', 'basic', 'rapid', 'heavy', 'scout', 'rapid', 'heavy']
  ];

  global.Arcade.rules.retro.battlecity = {
    GRID, TILE, TANK_SIZE, makeStageGrid, fortifyEagle, tankBlocked, resolveShellTileHit, POWERUPS, STAGE_QUEUES
  };

  global.Arcade.register('battlecity', api => {
    const s = createScreen(api, {
      bgm: 'battlecity',
      buttons: [
        { label: '←', key: 'ArrowLeft', action: 'left' },
        { label: '↑', key: 'ArrowUp', action: 'up' },
        { label: '↓', key: 'ArrowDown', action: 'down' },
        { label: '→', key: 'ArrowRight', action: 'right' },
        { label: '开炮 · 空格', key: ' ', kind: 'action', action: 'fire' }
      ],
      hint: 'WASD/方向键 驾驶坦克 · 空格/J 发射炮弹 · 守护底部金色雄鹰，抢红坦克掉落的经典道具！'
    });

    let stageIndex = 0;
    let grid = makeStageGrid(0);
    let score = 0;
    let kills = 0;
    let eagleAlive = true;
    let freezeTimer = 0;
    let shovelTimer = 0;
    let spawnTimer = 0.6;
    let spawnSlot = 0;

    let queue = [];
    const enemies = [];
    const bullets = [];
    const items = [];

    const player = {
      x: 8 * TILE + 2, y: 24 * TILE + 2, dir: 'up',
      lives: 3, level: 1, shield: 3.0, fireCd: 0, tread: 0
    };

    function loadStage(idx) {
      stageIndex = idx;
      grid = makeStageGrid(idx);
      queue = [...STAGE_QUEUES[idx]];
      enemies.length = 0;
      bullets.length = 0;
      items.length = 0;
      freezeTimer = 0;
      shovelTimer = 0;
      spawnTimer = 0.5;
      player.x = 8 * TILE + 2;
      player.y = 24 * TILE + 2;
      player.dir = 'up';
      player.shield = 2.6;
      s.banner.show(`STAGE ${idx + 1} · ${['钢铁前哨', '双河渡口', '要塞决战'][idx]}`, `敌军 ${queue.length} 辆来袭，死守金色雄鹰！`, 2.0, '#ffd659');
    }

    loadStage(0);

    function spawnEnemy() {
      if (!queue.length || enemies.length >= 4) return;
      const slots = [2, 12 * TILE + 2, 24 * TILE + 2];
      const sx = slots[spawnSlot % 3];
      spawnSlot++;
      if (enemies.some(e => Math.abs(e.x - sx) < 30 && e.y < 36)) return;
      const kind = queue.shift();
      const bonus = (queue.length % 3 === 1);
      const stats = {
        basic: { hp: 1, speed: 62, fireRate: 1.55, bulletSpeed: 215, pts: 100 },
        scout: { hp: 1, speed: 94, fireRate: 1.35, bulletSpeed: 235, pts: 150 },
        rapid: { hp: 1, speed: 70, fireRate: 0.95, bulletSpeed: 275, pts: 200 },
        heavy: { hp: 3, speed: 54, fireRate: 1.30, bulletSpeed: 240, pts: 350 }
      }[kind];
      enemies.push({
        x: sx, y: 2, dir: 'down', kind, bonus,
        hp: stats.hp, maxHp: stats.hp, speed: stats.speed,
        fireRate: stats.fireRate, bulletSpeed: stats.bulletSpeed, pts: stats.pts,
        fireCd: 0.9, turnCd: 1.2 + api.random() * 1.2, tread: 0
      });
    }

    function dropPowerup() {
      const kind = POWERUPS[api.int(0, POWERUPS.length - 1)];
      const x = api.int(2, GRID - 4) * TILE;
      const y = api.int(3, GRID - 6) * TILE;
      items.push({ x, y, kind, life: 13 });
    }

    function applyPowerup(kind) {
      s.audio.play('powerup');
      s.particles.text(BOARD_X + player.x + 13, BOARD_Y + player.y - 6, POWERUP_LABELS[kind], '#ffe066', 1.2);
      score += 250;
      api.score(score);
      if (kind === 'star') player.level = Math.min(3, player.level + 1);
      else if (kind === 'bomb') {
        s.audio.play('explosion');
        s.shake.trigger(8, 0.35);
        for (const e of enemies) {
          score += e.pts; kills++;
          s.particles.burst(api, BOARD_X + e.x + 13, BOARD_Y + e.y + 13, 12, ['#ff9f43', '#ff5252', '#ffe066'], 160);
        }
        api.score(score);
        enemies.length = 0;
      } else if (kind === 'clock') freezeTimer = 8.0;
      else if (kind === 'helmet') player.shield = 8.5;
      else if (kind === 'shovel') { fortifyEagle(grid, 2); shovelTimer = 12.0; }
    }

    function firePlayer() {
      const maxShots = player.level >= 3 ? 2 : 1;
      const ownShots = bullets.filter(b => b.friendly).length;
      if (player.fireCd > 0 || ownShots >= maxShots) return;
      const [dx, dy] = DIRS[player.dir];
      const spd = player.level >= 2 ? 340 : 265;
      bullets.push({
        x: player.x + TANK_SIZE / 2 + dx * 14,
        y: player.y + TANK_SIZE / 2 + dy * 14,
        vx: dx * spd, vy: dy * spd,
        friendly: true, level: player.level
      });
      player.fireCd = player.level >= 2 ? 0.22 : 0.32;
      s.audio.play('shoot');
    }

    function moveTank(tank, dir, speed, dt, others) {
      const [dx, dy] = DIRS[dir];
      let nx = tank.x + dx * speed * dt;
      let ny = tank.y + dy * speed * dt;
      if (dx !== 0) {
        const snapY = Math.round(tank.y / TILE) * TILE + 2;
        if (Math.abs(snapY - tank.y) <= 5) ny = snapY;
      } else {
        const snapX = Math.round(tank.x / TILE) * TILE + 2;
        if (Math.abs(snapX - tank.x) <= 5) nx = snapX;
      }
      if (tankBlocked(grid, nx, ny)) return false;
      const box = { x: nx, y: ny, w: TANK_SIZE, h: TANK_SIZE };
      for (const o of others) {
        if (o === tank) continue;
        if (overlap(box, { x: o.x, y: o.y, w: TANK_SIZE, h: TANK_SIZE })) return false;
      }
      tank.x = nx; tank.y = ny;
      tank.tread = (tank.tread || 0) + dt * 16;
      return true;
    }

    s.onPress(key => {
      if (key === ' ' || key === 'j' || key === 'z') firePlayer();
    });

    // High-detail FC Tank renderer with animated treads & upgraded turret geometry
    function drawTank(ctx, x, y, dir, bodyColor, darkColor, trimColor, level, tread, shield, elapsed) {
      const sx = Math.round(BOARD_X + x), sy = Math.round(BOARD_Y + y);
      const phase = Math.floor(tread || 0) % 2;
      // Animated ribbed tracks
      ctx.fillStyle = '#1b2029';
      if (dir === 'up' || dir === 'down') {
        ctx.fillRect(sx, sy + 1, 6, 24); ctx.fillRect(sx + 20, sy + 1, 6, 24);
        ctx.fillStyle = '#525f73';
        for (let ty = 2 + phase * 3; ty < 24; ty += 6) {
          ctx.fillRect(sx + 1, sy + ty, 4, 2); ctx.fillRect(sx + 21, sy + ty, 4, 2);
        }
      } else {
        ctx.fillRect(sx + 1, sy, 24, 6); ctx.fillRect(sx + 1, sy + 20, 24, 6);
        ctx.fillStyle = '#525f73';
        for (let tx = 2 + phase * 3; tx < 24; tx += 6) {
          ctx.fillRect(sx + tx, sy + 1, 2, 4); ctx.fillRect(sx + tx, sy + 21, 2, 4);
        }
      }
      // Armored chassis with beveled highlight
      ctx.fillStyle = darkColor; ctx.fillRect(sx + 4, sy + 4, 18, 18);
      ctx.fillStyle = bodyColor; ctx.fillRect(sx + 5, sy + 5, 16, 16);
      // Turret dome
      ctx.fillStyle = darkColor; ctx.fillRect(sx + 8, sy + 8, 10, 10);
      ctx.fillStyle = trimColor; ctx.fillRect(sx + 9, sy + 9, 8, 8);
      // Barrel (wider reinforced cannon at Lv3!)
      const bw = level >= 3 ? 6 : 4;
      const bo = Math.floor((26 - bw) / 2);
      ctx.fillStyle = level >= 3 ? '#fff3a8' : '#e2e8f0';
      if (dir === 'up') ctx.fillRect(sx + bo, sy - 4, bw, 14);
      else if (dir === 'down') ctx.fillRect(sx + bo, sy + 16, bw, 14);
      else if (dir === 'left') ctx.fillRect(sx - 4, sy + bo, 14, bw);
      else ctx.fillRect(sx + 16, sy + bo, 14, bw);

      if (shield > 0) {
        ctx.strokeStyle = Math.floor(elapsed * 14) % 2 ? '#70f3ff' : '#ffffff';
        ctx.lineWidth = 2;
        ctx.strokeRect(sx - 2, sy - 2, 30, 30);
      }
    }

    s.frame((dt, elapsed) => {
      player.fireCd = Math.max(0, player.fireCd - dt);
      player.shield = Math.max(0, player.shield - dt);
      freezeTimer = Math.max(0, freezeTimer - dt);
      if (shovelTimer > 0) {
        shovelTimer -= dt;
        if (shovelTimer <= 0) fortifyEagle(grid, 1);
      }

      let moveDir = null;
      if (s.held('ArrowUp', 'w')) moveDir = 'up';
      else if (s.held('ArrowDown', 's')) moveDir = 'down';
      else if (s.held('ArrowLeft', 'a')) moveDir = 'left';
      else if (s.held('ArrowRight', 'd')) moveDir = 'right';

      if (moveDir) {
        player.dir = moveDir;
        moveTank(player, moveDir, 108 + (player.level - 1) * 10, dt, enemies);
      }
      if (s.held(' ', 'j', 'z')) firePlayer();

      spawnTimer -= dt;
      if (spawnTimer <= 0) { spawnEnemy(); spawnTimer = 2.0; }

      if (freezeTimer <= 0) {
        const allTanks = [player, ...enemies];
        for (const e of enemies) {
          e.turnCd -= dt;
          e.fireCd -= dt;
          const moved = moveTank(e, e.dir, e.speed, dt, allTanks);
          if (!moved || e.turnCd <= 0) {
            e.turnCd = 0.8 + api.random() * 1.4;
            const choices = ['down', 'left', 'right', 'up'];
            e.dir = api.random() < 0.42 ? 'down' : choices[api.int(0, 3)];
          }
          if (e.fireCd <= 0) {
            e.fireCd = e.fireRate;
            const [dx, dy] = DIRS[e.dir];
            bullets.push({
              x: e.x + TANK_SIZE / 2 + dx * 14,
              y: e.y + TANK_SIZE / 2 + dy * 14,
              vx: dx * e.bulletSpeed, vy: dy * e.bulletSpeed,
              friendly: false, level: 1
            });
          }
        }
      }

      for (let i = bullets.length - 1; i >= 0; i--) {
        const b = bullets[i];
        b.x += b.vx * dt; b.y += b.vy * dt;

        let intercepted = false;
        for (let j = i - 1; j >= 0; j--) {
          const o = bullets[j];
          if (o.friendly !== b.friendly && Math.hypot(o.x - b.x, o.y - b.y) < 9) {
            bullets.splice(i, 1); bullets.splice(j, 1); i--;
            intercepted = true; break;
          }
        }
        if (intercepted) continue;

        const tileRes = resolveShellTileHit(grid, b.x, b.y, b.level, b.friendly);
        if (tileRes.eagleHit) {
          eagleAlive = false;
          s.audio.play('explosion');
          s.shake.trigger(10, 0.45);
          api.end('金色雄鹰基地被摧毁！调整防线重新出击。', score);
          return;
        }
        if (tileRes.stop) {
          if (tileRes.destroyed > 0) {
            s.audio.play('hit');
            s.particles.burst(api, BOARD_X + b.x, BOARD_Y + b.y, 5, ['#d97757', '#ffe066'], 90, 0, 3, 0.25);
          }
          bullets.splice(i, 1);
          continue;
        }

        const bBox = { x: b.x - 3, y: b.y - 3, w: 6, h: 6 };
        if (b.friendly) {
          let hitE = false;
          for (let ei = enemies.length - 1; ei >= 0; ei--) {
            const e = enemies[ei];
            if (overlap(bBox, { x: e.x, y: e.y, w: TANK_SIZE, h: TANK_SIZE })) {
              e.hp--; hitE = true;
              if (e.bonus) { e.bonus = false; dropPowerup(); }
              if (e.hp <= 0) {
                enemies.splice(ei, 1); kills++; score += e.pts; api.score(score);
                s.audio.play('explosion');
                s.particles.burst(api, BOARD_X + e.x + 13, BOARD_Y + e.y + 13, 14, ['#ff9f43', '#ff4757', '#ffe066'], 150);
                s.particles.text(BOARD_X + e.x + 13, BOARD_Y + e.y, '+' + e.pts, '#ffe066');
              } else s.audio.play('hit');
              break;
            }
          }
          if (hitE) { bullets.splice(i, 1); continue; }
        } else {
          if (overlap(bBox, { x: player.x, y: player.y, w: TANK_SIZE, h: TANK_SIZE })) {
            bullets.splice(i, 1);
            if (player.shield <= 0) {
              player.lives--; player.level = 1;
              s.audio.play('hurt'); s.shake.trigger(7, 0.25);
              s.particles.burst(api, BOARD_X + player.x + 13, BOARD_Y + player.y + 13, 16, ['#ff6b6b', '#ffe066'], 170);
              if (player.lives <= 0) { api.end('我方坦克全毁！下一局抢先升级星星火力。', score); return; }
              player.x = 8 * TILE + 2; player.y = 24 * TILE + 2; player.dir = 'up'; player.shield = 3.0;
            }
            continue;
          }
        }
      }

      for (let i = items.length - 1; i >= 0; i--) {
        const it = items[i];
        it.life -= dt;
        if (it.life <= 0) { items.splice(i, 1); continue; }
        if (overlap({ x: player.x, y: player.y, w: TANK_SIZE, h: TANK_SIZE }, { x: it.x, y: it.y, w: 24, h: 24 })) {
          items.splice(i, 1);
          applyPowerup(it.kind);
        }
      }

      if (queue.length === 0 && enemies.length === 0) {
        score += 500; api.score(score); s.audio.play('clear');
        if (stageIndex + 1 < STAGE_QUEUES.length) { loadStage(stageIndex + 1); return; }
        else { api.end('钢铁防线大捷！成功守卫三关基地！', score); return; }
      }

      // Render
      const ctx = s.ctx;
      const sh = s.shake.offset(elapsed);
      ctx.save();
      ctx.translate(sh.x, sh.y);

      ctx.fillStyle = '#242936'; ctx.fillRect(0, 0, W, H);
      ctx.fillStyle = '#0c1018'; ctx.fillRect(BOARD_X, BOARD_Y, BOARD_SIZE, BOARD_SIZE);

      for (let r = 0; r < GRID; r++) {
        for (let c = 0; c < GRID; c++) {
          const t = grid[r][c];
          if (t === 0 || t === 4) continue;
          const tx = BOARD_X + c * TILE, ty = BOARD_Y + r * TILE;
          if (t === 1) {
            ctx.fillStyle = '#8f3422'; ctx.fillRect(tx, ty, TILE, TILE);
            ctx.fillStyle = '#d96b4d'; ctx.fillRect(tx + 1, ty + 1, TILE - 2, 5);
            ctx.fillRect(tx + 1, ty + 8, 6, 5); ctx.fillRect(tx + 8, ty + 8, 6, 5);
          } else if (t === 2) {
            ctx.fillStyle = '#6f7e96'; ctx.fillRect(tx, ty, TILE, TILE);
            ctx.fillStyle = '#dce7f7'; ctx.fillRect(tx + 2, ty + 2, TILE - 4, TILE - 4);
            ctx.fillStyle = '#9aa8bd'; ctx.fillRect(tx + 5, ty + 5, 5, 5);
          } else if (t === 3) {
            ctx.fillStyle = '#1b5a96'; ctx.fillRect(tx, ty, TILE, TILE);
            ctx.fillStyle = '#5bb8ff';
            ctx.fillRect(tx + ((Math.floor(elapsed * 8) + r) % 4) * 2, ty + 5, 7, 2);
          } else if (t === 5) {
            ctx.fillStyle = '#9fd8f0'; ctx.fillRect(tx, ty, TILE, TILE);
            ctx.fillStyle = '#e0f7ff'; ctx.fillRect(tx + 3, ty + 3, 6, 3);
          }
        }
      }

      // Detailed Golden Eagle Base (2x2 half-tiles = 30x30)
      const ex = BOARD_X + 12 * TILE, ey = BOARD_Y + 24 * TILE;
      if (eagleAlive) {
        drawSprite(ctx, EAGLE_ALIVE, EAGLE_PAL, ex, ey, 2, false);
      } else {
        ctx.fillStyle = '#4a5568'; ctx.fillRect(ex + 4, ey + 4, 22, 22);
      }

      drawTank(ctx, player.x, player.y, player.dir, '#f2c14e', '#a87c1e', '#fff0a6', player.level, player.tread, player.shield, elapsed);
      for (const e of enemies) {
        const flashBonus = e.bonus && Math.floor(elapsed * 10) % 2 === 0;
        const body = flashBonus ? '#ff4757'
          : e.kind === 'heavy' ? (e.hp === 3 ? '#3fa34d' : e.hp === 2 ? '#e9c46a' : '#e2e8f0')
          : e.kind === 'scout' ? '#56cfe1'
          : e.kind === 'rapid' ? '#f77f00' : '#94a3b8';
        const dark = flashBonus ? '#a31c2b' : '#475569';
        drawTank(ctx, e.x, e.y, e.dir, body, dark, '#e2e8f0', 1, e.tread, 0, elapsed);
      }

      for (const b of bullets) {
        ctx.fillStyle = b.friendly ? '#fff3a8' : '#ff6b6b';
        ctx.fillRect(Math.round(BOARD_X + b.x - 3), Math.round(BOARD_Y + b.y - 3), 6, 6);
      }

      // Camo bushes drawn over tanks
      for (let r = 0; r < GRID; r++) {
        for (let c = 0; c < GRID; c++) {
          if (grid[r][c] !== 4) continue;
          const tx = BOARD_X + c * TILE, ty = BOARD_Y + r * TILE;
          ctx.fillStyle = 'rgba(38, 148, 68, 0.9)'; ctx.fillRect(tx, ty, TILE, TILE);
          ctx.fillStyle = '#74e890'; ctx.fillRect(tx + 2, ty + 2, 4, 4); ctx.fillRect(tx + 9, ty + 8, 4, 4);
        }
      }

      for (const it of items) {
        if (it.life < 3 && Math.floor(elapsed * 12) % 2 === 0) continue;
        const ix = BOARD_X + it.x, iy = BOARD_Y + it.y;
        ctx.fillStyle = '#1b2434'; ctx.fillRect(ix, iy, 24, 24);
        ctx.strokeStyle = '#ffd659'; ctx.lineWidth = 2; ctx.strokeRect(ix + 1, iy + 1, 22, 22);
        const icon = { star: '★', bomb: '●', clock: '◷', helmet: '◈', shovel: '▲' }[it.kind];
        ctx.fillStyle = '#ffd659'; ctx.font = 'bold 15px monospace'; ctx.textAlign = 'center';
        ctx.fillText(icon, ix + 12, iy + 18); ctx.textAlign = 'left';
      }

      // Classic FC Right-side Status Panel
      const px = BOARD_X + BOARD_SIZE + 22;
      ctx.fillStyle = '#1a202c'; ctx.fillRect(px, BOARD_Y, 212, BOARD_SIZE);
      ctx.strokeStyle = '#475569'; ctx.strokeRect(px + 0.5, BOARD_Y + 0.5, 211, BOARD_SIZE - 1);

      ctx.fillStyle = '#ffe066'; ctx.font = 'bold 15px "PingFang SC", sans-serif';
      ctx.fillText(`第 ${stageIndex + 1} / 3 关`, px + 16, BOARD_Y + 30);

      const rem = queue.length + enemies.length;
      ctx.fillStyle = '#cbd5e1'; ctx.font = 'bold 12px "PingFang SC", sans-serif';
      ctx.fillText(`剩余敌军 (${rem})`, px + 16, BOARD_Y + 60);
      for (let i = 0; i < rem; i++) {
        const col = i % 5, row = Math.floor(i / 5);
        ctx.fillStyle = '#ff7b54'; ctx.fillRect(px + 18 + col * 24, BOARD_Y + 72 + row * 20, 14, 12);
      }

      ctx.fillStyle = '#f8fafc';
      ctx.fillText(`我方生命：${player.lives}`, px + 16, BOARD_Y + 215);
      ctx.fillText(`火力等级：Lv.${player.level} ${player.level === 3 ? '(穿钢板)' : ''}`, px + 16, BOARD_Y + 242);
      ctx.fillText(`累计击毁：${kills} 辆`, px + 16, BOARD_Y + 269);

      if (freezeTimer > 0) { ctx.fillStyle = '#70f3ff'; ctx.fillText(`⏱️ 冻结敌军 ${Math.ceil(freezeTimer)}s`, px + 16, BOARD_Y + 305); }
      if (shovelTimer > 0) { ctx.fillStyle = '#a8ff8c'; ctx.fillText(`🔧 钢板基地 ${Math.ceil(shovelTimer)}s`, px + 16, BOARD_Y + 328); }
      if (player.shield > 0) { ctx.fillStyle = '#ffd659'; ctx.fillText(`🛡️ 无敌护盾 ${Math.ceil(player.shield)}s`, px + 16, BOARD_Y + 351); }

      s.particles.draw(ctx, 0, 0);
      drawScanlines(ctx);
      ctx.restore();
      s.banner.draw(ctx);
      api.status(`第 ${stageIndex + 1}/3 关 · 生命 ${player.lives} · 火力 Lv.${player.level} · 剩余敌军 ${rem}`);
    });

    return {
      getState: () => ({
        stage: stageIndex + 1, score, kills, eagleAlive,
        remainingEnemies: queue.length + enemies.length,
        activeEnemies: enemies.length,
        freezeTimer: Math.round(freezeTimer * 10) / 10,
        shovelTimer: Math.round(shovelTimer * 10) / 10,
        player: { x: Math.round(player.x), y: Math.round(player.y), dir: player.dir, lives: player.lives, level: player.level, shield: Math.round(player.shield * 10) / 10 },
        items: items.map(i => i.kind)
      })
    };
  });
})(typeof window !== 'undefined' ? window : globalThis);
