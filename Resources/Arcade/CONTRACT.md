# Offline arcade module contract

Each module is a strict-mode IIFE and registers factories with `Arcade.register(id, factory)`. No imports, downloads, external assets, network access, eval, or native bridge access. The shell owns pause/resume/restart, score persistence and the three-minute break.

Factory receives `api`:

- `root`: empty DOM container (`.game-content`) for this game. Use native HTML buttons, readable Chinese instructions.
- `el(tag, className = '', text = '')`: create a DOM element; append yourself.
- `button(text, handler, className = '')`: creates a button, automatically guarded while paused/finished and tracked for cleanup.
- `on(target, event, handler)`: registers an event listener guarded while playing, removes it on disposal. Do not register listeners directly on window/document.
- `onKey(handler)`: called with `(key, down, event)`; key is `KeyboardEvent.key`, repeat events possible. `api.keys` Set contains currently held keys. P/Escape are reserved for shell pause.
- `canvas(width=720,height=400)`: creates and appends canvas, returns `{canvas,ctx,width,height}`; use client bounding rect to map pointer coordinates.
- `loop(callback)`: frame callback `(dt,elapsed)` where `dt` is capped at 0.05s and elapsed is active simulation time. No custom requestAnimationFrame or timers.
- `after(seconds,fn)`, `every(seconds,fn)`: active-play timers, automatically frozen and removed on pause/disposal. Return cancel function.
- `random()`: seeded [0,1), `int(min,max)`: inclusive seeded integer. `shuffle(array)`: shuffled COPY.
- `status(text)`: update HUD status.
- `score(value)`: report a nonnegative integer score (local per-game maximum saved by shell).
- `end(message, score?)`: finish session and show result overlay; input/timers stop.
- `onCleanup(callback)`: register cleanup for extra resources.
- `load()`: returns a deep JSON copy of the local story save, or null. Validate the schema and version before using it; invalid saves must start safely.
- `save(state)`: persist a JSON object (maximum 64 KiB UTF-8). Save every actual choice/turn, including your RNG state and result. Non-finite numbers, functions and cyclic objects are rejected. Storage is isolated per game, outside health history. `clearSave()` removes it. Do not clear progress on disposal.

Factory must return `{getState:()=>({...})}` with a JSON-safe meaningful snapshot for smoke tests (board/score/phase or equivalent). No test-only fake results. Expose normal pure rule helpers as `Arcade.rules.<familyName>` if useful for unit tests.

Common CSS: `.game-stack`, `.game-row`, `.game-grid`, `.tile`, `.selected`, `.muted`, `.game-note`, `.game-toolbar`, `.choice`, `.good`, `.bad`, `.stat`, `.big-number`. Use semantic buttons and aria labels for board cells. Optional scoped stylesheet per family. Every game must include real loss/win or replay rules, and start playable immediately.

Metadata lives in `<family>-catalog.json` as array: `{id,title,category,summary,instructions,icon}`. Categories: 童年回忆, 益智棋盘, 街机动作, 脑力与纸牌, 悬疑与生存. Story entries also include duration, difficulty and contentNote. Retro entries also include duration and difficulty. Instructions are Chinese; IDs are unique stable ASCII. The three story games support persistent saves; existing short games and retro action games keep their single-session high-score behavior.

Testing: own `<family>` module files only; tests in `tests/arcade/<family>.test.js`, run via `node --test`. Root will supply `tests/arcade/harness.js` exposing `createGame(id,{seed:1})`, returning `{api,instance,root,tick(seconds),key(key,down),click(element),snapshot(),dispose(),phase,score,status}` and auto loads all modules. Harness DOM supports standard createElement/append/replaceChildren/querySelector(All)/classList/textContent/dataset/style and a no-op 2D canvas. Use rule tests and real input state assertions per game.
