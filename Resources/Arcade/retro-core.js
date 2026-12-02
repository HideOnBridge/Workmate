(function (global) {
  'use strict';

  const W = 720, H = 420;
  const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
  const overlap = (a, b) => a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
  const lerp = (a, b, t) => a + (b - a) * t;

  function normKey(key) {
    if (!key) return '';
    return key.length === 1 ? key.toLowerCase() : key;
  }

  // Original upbeat 8-bit chiptune patterns (Hz note pairs: [lead, bass])
  const BGM_TRACKS = {
    contra: {
      step: 0.145,
      notes: [
        [330, 110], [330, 0], [392, 110], [440, 0], [494, 147], [440, 0], [392, 131], [330, 0],
        [294, 98], [330, 0], [392, 98], [330, 0], [262, 131], [294, 0], [330, 110], [0, 0],
        [440, 147], [440, 0], [494, 147], [523, 0], [587, 165], [523, 0], [494, 147], [440, 0],
        [392, 131], [440, 0], [494, 147], [392, 0], [330, 110], [0, 110], [330, 110], [0, 0]
      ]
    },
    brawler: {
      step: 0.15,
      notes: [
        [392, 131], [0, 0], [440, 131], [494, 0], [523, 165], [494, 0], [440, 147], [392, 0],
        [330, 110], [392, 0], [440, 110], [0, 0], [392, 131], [330, 0], [294, 98], [0, 0],
        [523, 175], [0, 0], [587, 175], [523, 0], [494, 147], [440, 0], [392, 131], [440, 0],
        [494, 147], [523, 0], [587, 196], [494, 0], [523, 131], [0, 0], [392, 131], [0, 0]
      ]
    },
    island: {
      step: 0.16,
      notes: [
        [523, 131], [659, 0], [784, 196], [659, 0], [587, 147], [659, 0], [523, 131], [0, 0],
        [440, 175], [523, 0], [659, 175], [523, 0], [587, 196], [0, 0], [494, 196], [0, 0],
        [523, 131], [659, 0], [784, 196], [880, 0], [784, 175], [659, 0], [587, 147], [523, 0],
        [440, 175], [494, 0], [523, 131], [587, 0], [523, 131], [0, 0], [392, 196], [0, 0]
      ]
    },
    battlecity: {
      step: 0.17,
      notes: [
        [262, 131], [330, 0], [392, 131], [0, 0], [392, 196], [330, 0], [294, 147], [0, 0],
        [330, 165], [392, 0], [440, 175], [392, 0], [330, 131], [0, 0], [262, 131], [0, 0],
        [294, 147], [349, 0], [440, 175], [0, 0], [392, 196], [349, 0], [330, 165], [0, 0],
        [294, 147], [330, 0], [294, 147], [247, 0], [262, 131], [0, 0], [0, 0], [0, 0]
      ]
    },
    plumber: {
      step: 0.15,
      notes: [
        [659, 165], [659, 0], [0, 165], [659, 0], [0, 131], [523, 0], [659, 165], [0, 0],
        [784, 196], [0, 0], [0, 0], [0, 0], [392, 98], [0, 0], [0, 0], [0, 0],
        [523, 131], [0, 0], [392, 98], [0, 0], [330, 165], [0, 0], [440, 175], [0, 0],
        [494, 196], [0, 0], [466, 185], [440, 0], [392, 131], [659, 0], [784, 196], [880, 0]
      ]
    }
  };

  function createAudio(api, bgmName) {
    let ctx = null;
    let enabled = true;
    let unlocked = false;
    let bgmTimer = 0;
    let bgmStep = 0;
    const track = bgmName ? BGM_TRACKS[bgmName] : null;
    const AudioCtor = typeof global.AudioContext === 'function'
      ? global.AudioContext
      : typeof global.webkitAudioContext === 'function'
        ? global.webkitAudioContext
        : null;

    function ensure() {
      if (!enabled || !AudioCtor) return null;
      if (!ctx) {
        try { ctx = new AudioCtor(); } catch (_) { return null; }
      }
      if (ctx.state === 'suspended') {
        try { ctx.resume(); } catch (_) { /* ignore autoplay restriction */ }
      }
      return ctx;
    }

    function tone(freq, endFreq, dur, type, vol, delay = 0) {
      const ac = ensure();
      if (!ac) return;
      try {
        const now = ac.currentTime + delay;
        const osc = ac.createOscillator();
        const gain = ac.createGain();
        osc.type = type || 'square';
        osc.frequency.setValueAtTime(Math.max(40, freq), now);
        if (endFreq && endFreq !== freq) {
          osc.frequency.exponentialRampToValueAtTime(Math.max(40, endFreq), now + dur);
        }
        gain.gain.setValueAtTime(vol || 0.08, now);
        gain.gain.exponentialRampToValueAtTime(0.0008, now + dur);
        osc.connect(gain);
        gain.connect(ac.destination);
        osc.start(now);
        osc.stop(now + dur + 0.01);
      } catch (_) { /* audio optional */ }
    }

    function noise(dur, vol, delay = 0) {
      const ac = ensure();
      if (!ac) return;
      try {
        const len = Math.max(1, Math.floor(ac.sampleRate * dur));
        const buf = ac.createBuffer(1, len, ac.sampleRate);
        const data = buf.getChannelData(0);
        let s = 12345;
        for (let i = 0; i < len; i++) {
          s = (Math.imul(s, 1664525) + 1013904223) >>> 0;
          data[i] = (s / 2147483648) - 1;
        }
        const src = ac.createBufferSource();
        src.buffer = buf;
        const gain = ac.createGain();
        const now = ac.currentTime + delay;
        gain.gain.setValueAtTime(vol || 0.09, now);
        gain.gain.exponentialRampToValueAtTime(0.001, now + dur);
        src.connect(gain);
        gain.connect(ac.destination);
        src.start(now);
      } catch (_) { /* audio optional */ }
    }

    api.onCleanup(() => {
      if (ctx) {
        try { ctx.close(); } catch (_) { /* ignore */ }
        ctx = null;
      }
    });

    return {
      get enabled() { return enabled; },
      unlock() { unlocked = true; },
      toggle() { enabled = !enabled; return enabled; },
      tickBgm(dt) {
        if (!enabled || !unlocked || !track || dt <= 0) return;
        bgmTimer += dt;
        if (bgmTimer < track.step) return;
        bgmTimer -= track.step;
        const [lead, bass] = track.notes[bgmStep % track.notes.length];
        bgmStep = (bgmStep + 1) % track.notes.length;
        if (lead > 0) tone(lead, lead, track.step * 0.82, 'square', 0.022);
        if (bass > 0) tone(bass, bass, track.step * 0.9, 'triangle', 0.032);
      },
      play(kind) {
        unlocked = true;
        if (!enabled) return;
        switch (kind) {
          case 'shoot': tone(760, 220, 0.065, 'square', 0.06); break;
          case 'spread': tone(620, 180, 0.08, 'sawtooth', 0.07); tone(920, 320, 0.07, 'square', 0.04); break;
          case 'laser': tone(1100, 380, 0.11, 'sawtooth', 0.065); break;
          case 'jump': tone(240, 580, 0.11, 'square', 0.06); break;
          case 'stomp': tone(190, 440, 0.09, 'triangle', 0.09); break;
          case 'punch': tone(190, 75, 0.065, 'square', 0.08); noise(0.05, 0.07); break;
          case 'heavy': tone(150, 55, 0.11, 'sawtooth', 0.1); noise(0.09, 0.09); break;
          case 'throw': tone(260, 520, 0.11, 'triangle', 0.08); break;
          case 'shock': tone(840, 210, 0.14, 'sawtooth', 0.08); noise(0.11, 0.08); break;
          case 'super':
            tone(330, 660, 0.09, 'sawtooth', 0.08, 0);
            tone(440, 880, 0.12, 'square', 0.08, 0.08);
            noise(0.14, 0.07, 0.06);
            break;
          case 'hit': tone(280, 110, 0.06, 'square', 0.06); break;
          case 'hurt': tone(280, 90, 0.18, 'sawtooth', 0.085); break;
          case 'explosion': tone(130, 42, 0.22, 'sawtooth', 0.09); noise(0.22, 0.1); break;
          case 'coin': tone(988, 988, 0.05, 'square', 0.06, 0); tone(1319, 1319, 0.11, 'square', 0.06, 0.05); break;
          case 'pickup': tone(523, 784, 0.07, 'square', 0.06, 0); tone(784, 1046, 0.09, 'square', 0.06, 0.07); break;
          case 'powerup':
            [523, 659, 784, 1046].forEach((f, i) => tone(f, f, 0.07, 'square', 0.065, i * 0.065));
            break;
          case 'clear':
            [523, 659, 784, 659, 1046].forEach((f, i) => tone(f, f, i === 4 ? 0.22 : 0.08, 'square', 0.07, i * 0.085));
            break;
          case 'boss':
            tone(160, 110, 0.14, 'sawtooth', 0.08, 0);
            tone(140, 95, 0.16, 'sawtooth', 0.08, 0.16);
            break;
          default: break;
        }
      }
    };
  }

  function createParticles() {
    const items = [];
    const texts = [];
    return {
      spawn(x, y, vx, vy, color, size, life, gravity = 0) {
        if (items.length >= 140) items.shift();
        items.push({ x, y, vx, vy, color, size, life, maxLife: life, gravity });
      },
      burst(api, x, y, count, colors, speed = 150, gravity = 280, size = 4, life = 0.45) {
        for (let i = 0; i < count; i++) {
          const ang = api.random() * Math.PI * 2;
          const spd = speed * (0.35 + api.random() * 0.75);
          const color = colors[api.int(0, colors.length - 1)];
          this.spawn(x, y, Math.cos(ang) * spd, Math.sin(ang) * spd - 35, color, size, life * (0.7 + api.random() * 0.5), gravity);
        }
      },
      text(x, y, label, color = '#ffe56b', life = 0.75) {
        if (texts.length >= 24) texts.shift();
        texts.push({ x, y, label: String(label), color, life, maxLife: life });
      },
      update(dt) {
        for (let i = items.length - 1; i >= 0; i--) {
          const p = items[i];
          p.life -= dt;
          if (p.life <= 0) { items.splice(i, 1); continue; }
          p.vy += p.gravity * dt;
          p.x += p.vx * dt;
          p.y += p.vy * dt;
        }
        for (let i = texts.length - 1; i >= 0; i--) {
          const t = texts[i];
          t.life -= dt;
          if (t.life <= 0) { texts.splice(i, 1); continue; }
          t.y -= 34 * dt;
        }
      },
      draw(ctx, camX = 0, camY = 0) {
        for (const p of items) {
          ctx.globalAlpha = clamp(p.life / p.maxLife, 0, 1);
          ctx.fillStyle = p.color;
          ctx.fillRect(Math.round(p.x - camX - p.size / 2), Math.round(p.y - camY - p.size / 2), p.size, p.size);
        }
        ctx.globalAlpha = 1;
        ctx.font = 'bold 13px ui-monospace, Menlo, "PingFang SC", monospace';
        ctx.textAlign = 'center';
        for (const t of texts) {
          ctx.globalAlpha = clamp(t.life / t.maxLife, 0, 1);
          const sx = Math.round(t.x - camX), sy = Math.round(t.y - camY);
          ctx.fillStyle = '#0c1018';
          ctx.fillText(t.label, sx + 1, sy + 1);
          ctx.fillStyle = t.color;
          ctx.fillText(t.label, sx, sy);
        }
        ctx.globalAlpha = 1;
        ctx.textAlign = 'left';
      },
      clear() { items.length = 0; texts.length = 0; }
    };
  }

  function createShake() {
    let mag = 0, timer = 0, total = 0.01;
    return {
      trigger(m = 5, dur = 0.18) { mag = Math.max(mag, m); timer = Math.max(timer, dur); total = Math.max(dur, 0.01); },
      update(dt) { timer = Math.max(0, timer - dt); if (timer <= 0) mag = 0; },
      offset(elapsed) {
        if (timer <= 0 || mag <= 0) return { x: 0, y: 0 };
        const amp = mag * (timer / total);
        return { x: Math.round(Math.sin(elapsed * 97) * amp), y: Math.round(Math.cos(elapsed * 83) * amp) };
      }
    };
  }

  function createBanner() {
    let title = '', sub = '', timer = 0, accent = '#ffd659';
    return {
      show(t, s = '', dur = 1.9, color = '#ffd659') { title = t; sub = s; timer = dur; accent = color; },
      update(dt) { if (timer > 0) timer = Math.max(0, timer - dt); },
      get active() { return timer > 0; },
      draw(ctx) {
        if (timer <= 0) return;
        const alpha = clamp(timer * 2.5, 0, 1);
        ctx.save();
        ctx.globalAlpha = alpha;
        ctx.fillStyle = 'rgba(10, 14, 24, 0.84)';
        ctx.fillRect(150, 148, 420, 90);
        ctx.strokeStyle = accent;
        ctx.lineWidth = 2;
        ctx.strokeRect(152, 150, 416, 86);
        ctx.fillStyle = accent;
        ctx.font = 'bold 23px ui-monospace, Menlo, "PingFang SC", sans-serif';
        ctx.textAlign = 'center';
        ctx.fillText(title, W / 2, 189);
        if (sub) {
          ctx.fillStyle = '#e7edf7';
          ctx.font = '600 13px "PingFang SC", system-ui, sans-serif';
          ctx.fillText(sub, W / 2, 217);
        }
        ctx.restore();
      }
    };
  }

  function drawSprite(ctx, rows, palette, x, y, scale = 2, flipX = false) {
    const h = rows.length, w = rows[0].length;
    const rx = Math.round(x), ry = Math.round(y);
    for (let r = 0; r < h; r++) {
      const line = rows[r];
      for (let c = 0; c < w; c++) {
        const ch = line[c];
        const color = palette[ch];
        if (!color) continue;
        const dx = flipX ? (w - 1 - c) : c;
        ctx.fillStyle = color;
        ctx.fillRect(rx + dx * scale, ry + r * scale, scale, scale);
      }
    }
  }

  function drawSpriteRotated(ctx, rows, palette, cx, cy, scale, angle) {
    const h = rows.length, w = rows[0].length;
    ctx.save();
    ctx.translate(Math.round(cx), Math.round(cy));
    ctx.rotate(angle);
    drawSprite(ctx, rows, palette, -(w * scale) / 2, -(h * scale) / 2, scale, false);
    ctx.restore();
  }

  function drawScanlines(ctx) {
    ctx.fillStyle = 'rgba(0, 0, 0, 0.06)';
    for (let y = 0; y < H; y += 3) ctx.fillRect(0, y, W, 1);
  }

  function drawBar(ctx, x, y, w, h, ratio, fg, bg = '#1b2230', border = '#5d6b80') {
    const r = clamp(ratio, 0, 1);
    ctx.fillStyle = bg;
    ctx.fillRect(x, y, w, h);
    if (r > 0) {
      ctx.fillStyle = fg;
      ctx.fillRect(x + 1, y + 1, Math.max(0, Math.round((w - 2) * r)), h - 2);
    }
    ctx.strokeStyle = border;
    ctx.lineWidth = 1;
    ctx.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
  }

  function createScreen(api, config) {
    const wrap = api.el('div', 'retro-wrap');
    const bezel = api.el('div', 'retro-bezel');
    const canvas = api.el('canvas');
    canvas.width = W;
    canvas.height = H;
    canvas.setAttribute('aria-label', config.hint || '经典怀旧游戏画面');
    const ctx = canvas.getContext('2d');
    if (ctx) ctx.imageSmoothingEnabled = false;
    bezel.append(canvas);

    const bar = api.el('div', 'retro-bar');
    const audio = createAudio(api, config.bgm);
    const heldButtons = new Set();
    const pulses = {};
    let keyPressHandler = () => {};

    for (const item of config.buttons || []) {
      const cls = item.kind === 'action' ? 'retro-btn-action' : item.kind === 'special' ? 'retro-btn-special' : '';
      const btn = api.button(item.label, () => {
        audio.unlock();
        pulses[normKey(item.key)] = item.pulse ?? 0.16;
        keyPressHandler(normKey(item.key));
      }, cls);
      if (item.action) btn.dataset.action = item.action;
      api.on(btn, 'pointerdown', event => {
        audio.unlock();
        const k = normKey(item.key);
        heldButtons.add(k);
        api.keys.add(item.key);
        keyPressHandler(k);
        if (btn.setPointerCapture && event.pointerId !== undefined) btn.setPointerCapture(event.pointerId);
      });
      const release = () => {
        heldButtons.delete(normKey(item.key));
        api.keys.delete(item.key);
      };
      for (const ev of ['pointerup', 'pointercancel', 'lostpointercapture']) api.on(btn, ev, release);
      api.onCleanup(release);
      bar.append(btn);
    }

    const sfxBtn = api.button('🔊 音效', () => {
      const on = audio.toggle();
      sfxBtn.textContent = on ? '🔊 音效' : '🔇 静音';
    }, 'retro-btn-sfx');
    sfxBtn.dataset.action = 'toggle-sfx';
    bar.append(sfxBtn);

    const hint = api.el('p', 'retro-keys-hint', config.hint || '');
    wrap.append(bezel, bar, hint);
    api.root.append(wrap);

    const heldNorm = new Set();
    api.onKey((key, down, event) => {
      const nk = normKey(key);
      if (down) {
        audio.unlock();
        if (event && event.preventDefault && ['ArrowLeft', 'ArrowRight', 'ArrowUp', 'ArrowDown', ' '].includes(key)) {
          event.preventDefault();
        }
        const fresh = !heldNorm.has(nk);
        heldNorm.add(nk);
        if (fresh) keyPressHandler(nk);
      } else {
        heldNorm.delete(nk);
      }
    });

    const particles = createParticles();
    const shake = createShake();
    const banner = createBanner();

    function held(...keys) {
      for (const k of keys) {
        const nk = normKey(k);
        if (heldButtons.has(nk) || pulses[nk] > 0) return true;
        for (const active of api.keys) {
          if (normKey(active) === nk) return true;
        }
      }
      return false;
    }

    return {
      W, H, canvas, ctx, audio, particles, shake, banner,
      onPress(fn) { keyPressHandler = fn; },
      held,
      frame(fn) {
        api.loop((dt, elapsed) => {
          for (const k of Object.keys(pulses)) {
            pulses[k] -= dt;
            if (pulses[k] <= 0) delete pulses[k];
          }
          if (api.keys.size === 0) {
            heldNorm.clear();
            heldButtons.clear();
          }
          audio.tickBgm(dt);
          particles.update(dt);
          shake.update(dt);
          banner.update(dt);
          fn(dt, elapsed);
        });
        fn(0, 0);
      }
    };
  }

  global.RetroCore = {
    W, H, clamp, overlap, lerp, normKey,
    createAudio, createParticles, createShake, createBanner,
    drawSprite, drawSpriteRotated, drawScanlines, drawBar, createScreen
  };
  if (global.Arcade && global.Arcade.rules) {
    global.Arcade.rules.retro = global.Arcade.rules.retro || {};
  }
})(typeof window !== 'undefined' ? window : globalThis);
