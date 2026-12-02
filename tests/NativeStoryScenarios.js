/* Executed unchanged by macOS WKWebView. All progress comes from normal controls. */
(function () {
  'use strict';
  const reports = [], failures = [];
  const stage = document.getElementById('stage') || document.body;
  function expect(condition, message) { if (!condition) throw new Error(message); }

  function run(id, play) {
    const root = document.createElement('div');
    root.className = 'game-content';
    root.dataset.nativeScenario = id;
    stage.append(root);
    let session, writes = 0, actions = 0, clicks = 0, keys = 0;
    try {
      session = Arcade.createSession(id, {root, seed: 1, onSave() { writes++; }});
      function click(action) {
        const button = root.querySelector('[data-action="' + action + '"]');
        expect(button, 'missing control: ' + action);
        expect(!button.disabled, 'disabled control: ' + action);
        for (let parent = button; parent && parent !== root.parentNode; parent = parent.parentNode) {
          expect(!parent.hidden, 'hidden control: ' + action);
        }
        actions++; clicks++;
        button.click();
      }
      function key(name) {
        expect(session.phase === 'playing', 'keyboard input after campaign finished');
        actions++; keys++;
        session.key(name, true, {preventDefault() {}});
        session.key(name, false, {preventDefault() {}});
      }
      const details = play({session, root, click, key, state: () => session.snapshot()});
      const finalState = session.snapshot();
      expect(session.phase === 'finished', 'campaign did not finish');
      expect(writes > 0, 'campaign never saved');
      const reviewRoot = document.createElement('div');
      stage.append(reviewRoot);
      let review;
      try {
        review = Arcade.createSession(id, {root: reviewRoot, savedState: session.api.load()});
        expect(review.phase === 'finished', 'completed save did not restore its ending');
        expect(JSON.stringify(review.snapshot()) === JSON.stringify(finalState), 'completed save did not restore the same full snapshot');
      } finally {
        if (review) review.dispose();
        reviewRoot.remove();
      }
      expect(Number.isFinite(session.score), 'campaign score is not finite');
      reports.push({id, outcome: finalState.ending || finalState.outcome, actions, clicks, keyboardTurns: keys, score: session.score, saveWrites: writes, restoredEnding: true, ...details});
    } catch (error) {
      failures.push(id + ': ' + (error && error.message ? error.message : String(error)));
    } finally {
      if (session) session.dispose();
      root.remove();
    }
  }

  run('nightarchive', function ({click, state}) {
    function visit(id) { click('tab-story'); click('scene-' + id); click('investigate'); }
    function advance() { click('tab-story'); click('advance'); }
    function link(left, right, claim) {
      click('tab-evidence'); if (state().selected.length) click('clear'); click('clue-' + left); click('clue-' + right); click('link-' + claim);
    }
    visit('pier'); visit('clocktower'); visit('entrance');
    link('ferry', 'watch', 'timeline');
    advance();
    visit('archive'); visit('customs'); visit('waterlab'); visit('canalgate');
    link('keybook', 'brass', 'access'); link('manifest', 'lab', 'motive');
    advance();
    visit('northbank'); visit('boathouse'); visit('telegraph'); visit('shelter');
    link('canal', 'tapping', 'location');
    click('tab-story'); click('decide-rescue');
    const result = state();
    expect(result.ending === 'truth', 'expected truth, received ' + result.ending);
    expect(result.gear && result.backedUp && result.witnessSafe, 'rescue preparation, backups or witness protection absent');
    expect(result.deductions.length === 4 && result.mistakes.length === 0, 'evidence chain was not proven through controls');
    return {chapter: result.chapter + 1, investigated: result.visited.length, evidence: result.clues.length, provenDeductions: result.deductions.length, remainingActions: result.actions};
  });

  run('blackout', function ({session, click, state}) {
    click('start-normal');
    function choices() {
      let guard = 0;
      while (session.phase === 'playing' && state().pending) {
        expect(guard++ < 4, 'event choice loop');
        const s = state(), i = s.inventory;
        const policy = {
          child: i.meds > 1 ? 'help' : 'refuse',
          technician: i.food > 3 && i.water > 3 ? 'host' : 'refuse',
          voice: s.upgrades.radio && i.wire > 0 ? 'verify' : 'unplug',
          warehouse: 'leave', darkroom: i.cloth > 0 ? 'rope' : 'leave',
          flood: i.scrap > 6 ? 'valve' : 'seal',
          guard: i.meds > 1 ? 'treat' : i.water > 3 ? 'water' : 'leave',
          rations: i.food > 4 ? 'share' : i.scrap > 5 ? 'secure' : 'chase',
          names: i.food > 4 ? 'return' : 'copy',
          cough: i.cloth > 0 ? 'isolate' : i.meds > 0 ? 'medicine' : 'ignore',
          beacon: 'analyze', family: i.water > 5 ? 'supply' : 'mark',
          generator: i.fuel > 0 ? 'trade' : 'refuse', boat: i.meds > 1 ? 'donate' : 'listen'
        };
        const selected = policy[s.pending.id];
        expect(selected, 'no policy for event: ' + s.pending.id);
        click('choice-' + selected);
      }
    }
    function act(id, value) {
      choices();
      if (session.phase !== 'playing') return;
      if (id === 'project') click('tab-shelter');
      if (id === 'explore') click('tab-map');
      click(id + (value ? '-' + value : ''));
      choices();
    }
    let turns = 0;
    while (session.phase === 'playing') {
      expect(turns++ < 100, 'survival campaign failed to make progress');
      choices();
      if (session.phase !== 'playing') break;
      const s = state(), i = s.inventory, u = s.upgrades, nightsLeft = 8 - s.day;
      if (s.ap === 0) { act('night'); continue; }
      if ((s.injury >= 2 || s.hp <= 52) && i.meds > 0) { act('heal'); continue; }
      if (!u.power || !u.antenna || !u.radio) {
        if (!u.power && i.cell < 1) { act('explore', s.visits.substation < 3 ? 'substation' : 'tower'); continue; }
        const next = !u.power ? 'power' : !u.antenna ? 'antenna' : 'radio';
        const cost = next === 'power' ? {scrap: 2, cell: 1} : next === 'antenna' ? {scrap: 2, wire: 2} : {scrap: 2, wire: 1};
        if (i.wire < (cost.wire || 0)) { act('explore', s.visits.hardware < 3 ? 'hardware' : 'tower'); continue; }
        if (i.scrap < cost.scrap) { act('salvage'); continue; }
        act('project', next); continue;
      }
      if (s.signal < 3 && s.lastSignalDay !== s.day) { act('transmit'); continue; }
      if (!u.barricade && i.scrap >= 3) { act('project', 'barricade'); continue; }
      if (i.food < nightsLeft && s.visits.market < 3) { act('explore', 'market'); continue; }
      if (i.water < nightsLeft && s.visits.clinic < 3) { act('explore', 'clinic'); continue; }
      if (!u.cot && i.scrap >= 3) { act('project', 'cot'); continue; }
      if (s.hp <= 75 && i.meds > 0 && s.injury > 0) { act('heal'); continue; }
      act('rest');
    }
    const result = state();
    expect(['community', 'survivor'].includes(result.outcome), 'expected evacuation, received ' + result.outcome);
    expect(result.nights === 7 && result.day === 7, 'seven nights were not played');
    expect(result.signal === 3 && result.upgrades.radio, 'three-date radio rescue was not completed');
    expect(Arcade.rules.survival.validSave(result), 'completed survival save is invalid');
    return {day: result.day, nights: result.nights, signal: result.signal, helpedPeople: result.savedPeople, eventsResolved: result.history.length, hp: result.hp, sanity: result.sanity};
  });

  run('signalzero', function ({session, click, key, state}) {
    const rules = Arcade.rules.stealth;
    const directions = {up: 'ArrowUp', down: 'ArrowDown', left: 'ArrowLeft', right: 'ArrowRight'};
    function go(x, y) {
      let steps = 0;
      while (state().player.x !== x || state().player.y !== y) {
        expect(session.phase === 'playing', 'route ended before reaching ' + x + ',' + y);
        let s = state();
        const guard = s.guards[s.floor][0];
        if (guard.stun === 0 && s.inventory.sedative > 0 && Math.abs(guard.x - s.player.x) + Math.abs(guard.y - s.player.y) <= 2 && rules.los(s, s.floor, s.player, guard)) {
          click('sedative'); s = state();
        }
        // Pure path planning reads the current board; the resulting move still uses normal keyboard input.
        const next = rules.path(s, s.floor, s.player, {x, y})[0];
        expect(next, 'unreachable objective ' + x + ',' + y + ' on floor ' + s.floor);
        const direction = next.x > s.player.x ? 'right' : next.x < s.player.x ? 'left' : next.y > s.player.y ? 'down' : 'up';
        key(directions[direction]);
        expect(++steps < 100, 'route loop at ' + x + ',' + y);
      }
    }
    go(1, 5); expect(state().badge, 'badge not collected');
    go(6, 7); expect(state().caches[0], 'first-floor supplies not collected');
    go(7, 1); click('interact'); expect(state().archives[0], 'first archive not read');
    go(7, 5); click('interact'); expect(state().switches[0], 'first circuit not restored');
    go(11, 1); click('interact'); expect(state().floor === 1, 'second floor not reached');
    go(1, 5); click('interact'); expect(state().pendingRescue, 'researcher choice did not appear');
    click('rescue'); expect(state().rescued, 'researcher was not rescued');
    go(7, 5); click('interact'); expect(state().archives[1], 'second archive not read');
    go(9, 5); click('interact'); expect(state().switches[1], 'second circuit not restored');
    go(11, 1); click('interact'); expect(state().floor === 2, 'third floor not reached');
    go(7, 5); click('interact'); expect(state().switches[2], 'third circuit not restored');
    go(8, 1); click('interact'); expect(state().archives[2], 'third archive not read');
    go(11, 1); click('interact');
    const result = state();
    expect(result.outcome === 'truth', 'expected truth, received ' + result.outcome);
    expect(result.rescued && result.archives.every(Boolean) && result.switches.every(Boolean), 'escape skipped rescue, evidence or circuits');
    return {floor: result.floor + 1, rescued: result.rescued, evidence: result.archives.filter(Boolean).length, circuits: result.switches.filter(Boolean).length, turns: result.turn, resolve: result.resolve};
  });

  return JSON.stringify({reports, failures});
})();
