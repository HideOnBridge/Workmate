/* Executed unchanged by macOS WKWebView. Verifies all 5 childhood classics with real controls. */
(function () {
  'use strict';
  const reports = [], failures = [];
  const stage = document.getElementById('stage') || document.body;
  function expect(cond, msg) { if (!cond) throw new Error(msg); }

  function runRetro(id, play) {
    const root = document.createElement('div');
    root.className = 'game-content';
    stage.append(root);
    let session;
    try {
      session = Arcade.createSession(id, { root, seed: 19 });
      const canvas = root.querySelector('canvas');
      expect(canvas && canvas.width === 720 && canvas.height === 420, 'invalid canvas size');
      function step(sec) {
        const frames = Math.max(1, Math.ceil(sec * 60));
        for (let i = 0; i < frames; i++) session.tick(sec / frames);
      }
      function hold(key, sec) {
        session.key(key, true, { preventDefault() {} });
        step(sec);
        session.key(key, false, { preventDefault() {} });
      }
      function tap(key) {
        session.key(key, true, { preventDefault() {} });
        step(0.04);
        session.key(key, false, { preventDefault() {} });
      }
      const info = play({ session, root, step, hold, tap, state: () => session.snapshot() });
      session.pause();
      const frozen = JSON.stringify(session.snapshot());
      step(0.5);
      tap('ArrowRight');
      expect(JSON.stringify(session.snapshot()) === frozen, 'state changed during pause');
      session.resume();
      step(0.05);
      expect(Number.isFinite(session.score), 'non-finite score');
      reports.push({ id, score: session.score, ...info });
    } catch (error) {
      failures.push(id + ': ' + (error && error.message ? error.message : String(error)));
    } finally {
      if (session) session.dispose();
      root.remove();
    }
  }

  runRetro('contra', ({ hold, tap, step, state }) => {
    const x0 = state().player.x;
    for (const k of Arcade.rules.retro.contra.KONAMI) tap(k);
    expect(state().player.lives === 30, 'konami code failed');
    hold('ArrowRight', 0.7);
    tap('j');
    step(0.2);
    expect(state().player.x > x0 + 60, 'contra hero did not move');
    return { x: state().player.x, lives: state().player.lives, weapon: state().player.weapon };
  });

  runRetro('island', ({ hold, tap, state }) => {
    hold('ArrowRight', 1.45);
    expect(state().fruitsEaten >= 1, 'no fruit eaten');
    expect(state().eggsCracked >= 1, 'no egg cracked');
    expect(state().player.weapon === 'axe', 'stone axe not granted');
    tap('j');
    return { fruits: state().fruitsEaten, weapon: state().player.weapon, stamina: state().player.stamina };
  });

  runRetro('brawler', ({ hold, tap, step, state }) => {
    const z0 = state().player.z;
    hold('ArrowUp', 0.35);
    expect(state().player.z < z0, '2.5D Z movement failed');
    tap('l');
    expect(state().player.attackType === 'super', 'super move did not trigger');
    step(0.45);
    hold('ArrowRight', 0.8);
    tap('j');
    return { x: state().player.x, z: state().player.z, sp: state().player.sp };
  });

  runRetro('battlecity', ({ hold, tap, step, state }) => {
    const y0 = state().player.y;
    hold('ArrowUp', 0.55);
    expect(state().player.y < y0, 'tank did not drive up');
    tap(' ');
    step(0.8);
    expect(state().eagleAlive === true, 'eagle unexpectedly destroyed');
    expect(state().activeEnemies >= 1, 'enemies did not spawn');
    return { y: state().player.y, activeEnemies: state().activeEnemies, level: state().player.level };
  });

  runRetro('plumber', ({ hold, tap, step, state }) => {
    hold('ArrowRight', 0.9);
    expect(state().coins >= 1, 'no coin collected');
    tap(' ');
    step(0.45);
    return { x: state().hero.x, coins: state().coins, form: state().hero.form };
  });

  return JSON.stringify({ reports, failures });
})();
