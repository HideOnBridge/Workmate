(function () {
  'use strict';
  const $ = id => document.getElementById(id);
  let session = null, gameID = '', best = 0, last = 0, elapsed = 0, nextBreak = 180, breakDue = false;
  let savedState = null, persistent = false, overlayMode = '', endMessage = '';
  let saveRevision = 0;
  function bridge(type, data = {}) { window.webkit?.messageHandlers?.arcade?.postMessage({type, id: gameID, ...data}); }
  function overlay(title, detail, action, mode = 'pause') {
    overlayMode = mode; $('cancel-restart').hidden = mode !== 'restart';
    $('view-result').hidden = mode !== 'end' || !persistent;
    $('overlay-title').textContent = title; $('overlay-detail').textContent = detail;
    $('continue').textContent = action; $('overlay').hidden = false; $('game').inert = true;
    $('continue').focus();
  }
  function pause(reason = '') {
    if (session?.phase !== 'playing') return;
    session.pause(); $('pause').textContent = '继续';
    overlay(breakDue ? '起来走走吧' : '游戏已暂停', breakDue ? '已经持续玩了一会儿，看看远处，活动一下身体。' : reason || '进度保留在这里，准备好后继续。', breakDue ? '再玩 1 分钟' : '继续游戏');
  }
  function resume() {
    if (!session || session.phase !== 'paused' || overlayMode === 'restart') return;
    if (breakDue) { nextBreak = elapsed + 60; breakDue = false; }
    $('overlay').hidden = true; overlayMode = ''; $('game').inert = false; $('pause').textContent = '暂停';
    last = performance.now(); session.resume(); document.activeElement?.blur();
  }
  function start(id, options = {}) {
    session?.dispose(); session = null; gameID = id; best = options.best || 0;
    persistent = options.persistent === true; savedState = options.savedState ?? null; endMessage = '';
    elapsed = 0; nextBreak = 180; breakDue = false; last = performance.now();
    $('instructions').textContent = options.instructions || '';
    $('instructions').hidden = persistent;
    $('instructions-toggle').hidden = !persistent;
    $('instructions-toggle').setAttribute('aria-expanded', 'false');
    $('best').textContent = `最佳 ${best}`; $('score').textContent = '本局 0'; $('clock').textContent = '03:00 后休息';
    $('status').textContent = ''; $('overlay').hidden = true; $('game').inert = false; $('pause').textContent = '暂停';
    overlayMode = ''; $('cancel-restart').hidden = true; $('view-result').hidden = true;
    $('stage').scrollTop = 0;
    $('save-status').textContent = persistent ? (savedState ? '已恢复本机进度' : '自动存档') : '';
    try {
      session = Arcade.createSession(id, {root: $('game'), seed: options.seed, savedState,
        onSave(value) {
          savedState = value;
          if (persistent) {
            $('save-status').textContent = '正在保存…';
            bridge('save', {value, revision: ++saveRevision});
          }
        },
        onScore(value) {
          $('score').textContent = `本局 ${value}`;
          if (value > best) { best = value; $('best').textContent = `最佳 ${best}`; bridge('score', {value}); }
        },
        onStatus(value) { $('status').textContent = value; },
        onEnd(message, value) {
          endMessage = message;
          $('pause').textContent = '已结束';
          overlay('本局结束', `${message} · 本局 ${value}`, persistent ? '开始新篇章' : '再玩一局', 'end');
        }
      });
      bridge('started');
    } catch (error) {
      overlay('游戏暂时无法运行', String(error.message), '重新加载', 'error'); bridge('error', {message: String(error.message)});
    }
  }
  function performRestart() {
    if (persistent) bridge('save', {value: null, revision: ++saveRevision});
    start(gameID, {best, persistent, instructions: $('instructions').textContent});
  }
  function restart() {
    if (!persistent || !savedState) { performRestart(); return; }
    if (session?.phase === 'playing') { session.pause(); $('pause').textContent = '继续'; }
    overlay('重新开始这部作品？', '当前故事进度将被新存档替换，最高分会保留。选择「保留进度」可取消。', '确认重新开始', 'restart');
  }
  function cancelRestart() {
    if (overlayMode !== 'restart') return;
    if (session?.phase === 'finished') overlay('本局结束', endMessage, '开始新篇章', 'end');
    else overlay('进度已保留', '准备好后继续，或返回游戏厅，稍后从本机存档接着玩。', '继续游戏');
  }
  $('pause').onclick = () => { if (session?.phase === 'paused') resume(); else pause(); };
  $('instructions-toggle').onclick = () => {
    const hidden = !$('instructions').hidden;
    $('instructions').hidden = hidden;
    $('instructions-toggle').setAttribute('aria-expanded', String(!hidden));
  };
  $('restart').onclick = restart;
  $('continue').onclick = () => { if (overlayMode === 'restart') performRestart(); else if (session?.phase === 'paused') resume(); else restart(); };
  $('cancel-restart').onclick = cancelRestart;
  $('view-result').onclick = () => {
    if (overlayMode !== 'end' || session?.phase !== 'finished') return;
    $('overlay').hidden = true; $('game').inert = false; overlayMode = 'result';
    $('restart').focus();
  };
  $('leave').onclick = () => bridge('close');
  window.addEventListener('keydown', event => {
    if (event.metaKey || event.ctrlKey || event.altKey || event.isComposing) return;
    const editable = ['INPUT','TEXTAREA','SELECT'].includes(event.target.tagName);
    if (event.key === 'Escape' || (!editable && event.key.toLowerCase() === 'p')) {
      event.preventDefault(); if (event.repeat) return;
      if (overlayMode === 'restart') { cancelRestart(); return; }
      if (event.key === 'Escape') pause(); else if (session?.phase === 'paused') resume(); else pause(); return;
    }
    // Preserve native keyboard activation for focused board cells and controls.
    if (event.target.closest?.('button') && (event.key === ' ' || event.key === 'Enter')) return;
    if (!editable && (event.key.startsWith('Arrow') || event.key === ' ')) event.preventDefault();
    session?.key(event.key, true, event);
  });
  window.addEventListener('keyup', event => session?.key(event.key, false, event));
  window.addEventListener('blur', () => pause('已离开游戏窗口，返回后可继续。'));
  document.addEventListener('visibilitychange', () => { if (document.hidden) pause(); });
  function frame(now) {
    if (session?.phase === 'playing') {
      const dt = Math.max(0, (now - last) / 1000); elapsed += dt;
      if (elapsed >= nextBreak) { breakDue = true; pause(); } else {
        try { session.tick(dt); } catch (error) { pause(); bridge('error', {message: String(error.message)}); }
      }
      const remaining = Math.max(0, Math.ceil(nextBreak - elapsed));
      $('clock').textContent = `${String(Math.floor(remaining / 60)).padStart(2, '0')}:${String(remaining % 60).padStart(2, '0')} 后休息`;
    }
    last = now; requestAnimationFrame(frame);
  }
  window.ArcadeShell = {start, pause, resume, restart,
    saved(revision, success) {
      if (revision !== saveRevision || !persistent) return;
      $('save-status').textContent = success ? (savedState ? '进度已保存到本机' : '自动存档') : '存档未能保存，请暂时保留窗口';
    },
    snapshot: () => ({id: gameID, phase: session?.phase, score: session?.score, elapsed, best, breakDue, state: session?.snapshot()}),
    dispose() { session?.dispose(); session = null; }
  };
  window.addEventListener('error', event => bridge('error', {message: event.message}));
  requestAnimationFrame(frame);
})();
