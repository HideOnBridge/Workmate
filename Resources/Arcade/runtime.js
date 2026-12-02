(function (global) {
  'use strict';
  const factories = new Map();
  const Arcade = {
    rules: {},
    register(id, factory) {
      if (factories.has(id)) throw new Error(`重复游戏 ID：${id}`);
      factories.set(id, factory);
    },
    ids: () => [...factories.keys()],
    createSession(id, options) {
      const factory = factories.get(id);
      if (!factory) throw new Error(`未找到游戏：${id}`);
      const root = options.root;
      const doc = root.ownerDocument || global.document;
      let phase = 'playing', score = 0, status = '', elapsed = 0, disposed = false;
      let seed = (options.seed ?? Math.floor(Math.random() * 4294967296)) >>> 0;
      const keys = new Set(), cleanup = [], loops = [], keyListeners = [], timers = [];
      function copySave(value) {
        if (value === null || value === undefined) return null;
        if (typeof value !== 'object' || Array.isArray(value)) throw new Error('存档必须是对象');
        const json = JSON.stringify(value, (_, item) => {
          if (typeof item === 'number' && !Number.isFinite(item)) throw new Error('存档包含无效数值');
          if (['undefined', 'function', 'symbol', 'bigint'].includes(typeof item)) throw new Error('存档包含无效数据');
          return item;
        });
        if (encodeURIComponent(json).replace(/%[0-9A-F]{2}/g, 'x').length > 65536) throw new Error('存档超出容量');
        return JSON.parse(json);
      }
      let savedState = null;
      try { savedState = copySave(options.savedState); } catch (_) { /* A damaged save starts a new game. */ }
      const emitPhase = () => options.onPhase?.(phase);
      const guard = fn => (...args) => { if (!disposed && phase === 'playing') return fn(...args); };
      function on(target, event, fn) {
        const listener = guard(fn);
        target.addEventListener(event, listener);
        cleanup.push(() => target.removeEventListener(event, listener));
      }
      function timer(seconds, fn, repeat) {
        const entry = { at: elapsed + Math.max(0.001, seconds), interval: Math.max(0.001, seconds), fn, repeat, cancelled: false };
        timers.push(entry);
        return () => { entry.cancelled = true; };
      }
      const api = {
        root, keys,
        load() { return copySave(savedState); },
        save(value) {
          if (disposed) return;
          const next = copySave(value);
          options.onSave?.(copySave(next));
          savedState = next;
        },
        clearSave() { api.save(null); },
        el(tag, className = '', text = '') {
          const el = doc.createElement(tag); el.className = className; el.textContent = String(text); return el;
        },
        button(text, handler, className = '') {
          const button = api.el('button', className, text); button.type = 'button'; on(button, 'click', handler); return button;
        },
        on,
        onKey(fn) { keyListeners.push(fn); },
        canvas(width = 720, height = 400) {
          const canvas = api.el('canvas'); canvas.width = width; canvas.height = height;
          canvas.setAttribute('aria-label', '游戏画面；操作说明在上方，操作按钮在下方');
          root.append(canvas);
          return { canvas, ctx: canvas.getContext('2d'), width, height };
        },
        loop(fn) { loops.push(fn); },
        after(seconds, fn) { return timer(seconds, fn, false); },
        every(seconds, fn) { return timer(seconds, fn, true); },
        random() { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; },
        int(min, max) { return Math.floor(api.random() * (max - min + 1)) + min; },
        shuffle(array) {
          const copy = [...array];
          for (let i = copy.length - 1; i > 0; i--) { const j = api.int(0, i); [copy[i], copy[j]] = [copy[j], copy[i]]; }
          return copy;
        },
        status(text) { status = String(text); options.onStatus?.(status); },
        score(value) {
          if (!Number.isFinite(value) || disposed) return;
          score = Math.max(0, Math.floor(value)); options.onScore?.(score);
        },
        end(message, value) {
          if (disposed || phase === 'finished') return;
          if (value !== undefined) api.score(value);
          phase = 'finished'; keys.clear(); emitPhase(); options.onEnd?.(String(message), score);
        },
        onCleanup(fn) { cleanup.push(fn); }
      };
      let instance;
      try { instance = factory(api); } catch (error) { for (const fn of cleanup) fn(); throw error; }
      if (typeof instance?.getState !== 'function') throw new Error(`${id} 缺少游戏状态`);
      const session = {
        api, instance, root,
        get phase() { return phase; }, get score() { return score; }, get status() { return status; }, get elapsed() { return elapsed; },
        tick(seconds) {
          if (disposed || phase !== 'playing' || !Number.isFinite(seconds) || seconds <= 0) return;
          elapsed += seconds;
          for (const entry of [...timers]) {
            if (phase !== 'playing') break;
            if (!entry.cancelled && elapsed >= entry.at) {
              entry.cancelled = !entry.repeat; entry.at = elapsed + entry.interval; entry.fn();
            }
          }
          for (let i = timers.length - 1; i >= 0; i--) if (timers[i].cancelled) timers.splice(i, 1);
          for (const fn of loops) { if (phase !== 'playing') break; fn(Math.min(seconds, 0.05), elapsed); }
        },
        key(key, down, event = {}) {
          if (disposed || phase !== 'playing') return;
          if (down) keys.add(key); else keys.delete(key);
          for (const fn of keyListeners) { if (phase !== 'playing') break; fn(key, down, event); }
        },
        pause() { if (phase === 'playing') { phase = 'paused'; keys.clear(); emitPhase(); } },
        resume() { if (!disposed && phase === 'paused') { phase = 'playing'; emitPhase(); } },
        snapshot() { return JSON.parse(JSON.stringify(instance.getState())); },
        dispose() {
          if (disposed) return; disposed = true; phase = 'disposed'; keys.clear();
          for (const fn of cleanup) fn();
          cleanup.length = loops.length = timers.length = keyListeners.length = 0; root.replaceChildren();
        }
      };
      return session;
    }
  };
  global.Arcade = Arcade;
})(typeof window !== 'undefined' ? window : globalThis);
