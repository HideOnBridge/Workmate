import AppKit
import WebKit

/// Runs the shipped HTML, scripts and Canvas code in macOS WebKit with a real DOM.
@MainActor final class ArcadeWebKitRunner: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let view: WKWebView
    let source: URL
    let window: NSWindow
    let suite = "workmate.tests.webkit.\(UUID().uuidString)"
    var store: UserDefaults { UserDefaults(suiteName: suite)! }
    let stories = ["nightarchive", "blackout", "signalzero"]
    var saves: [String: Int] = [:]
    init(source: URL) {
        self.source = source
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.userContentController.addUserScript(WKUserScript(source: "window.qaErrors=[];window.addEventListener('error',e=>{if(e.message)window.qaErrors.push(e.message)});", injectionTime: .atDocumentStart, forMainFrameOnly: true))
        view = WKWebView(frame: NSRect(x: 0, y: 0, width: 850, height: 650), configuration: config)
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 850, height: 650), styleMask: [.borderless], backing: .buffered, defer: false)
        super.init()
        window.contentView = view
        view.navigationDelegate = self
        view.configuration.userContentController.add(self, name: "arcade")
    }
    func run() { view.loadFileURL(source, allowingReadAccessTo: source.deletingLastPathComponent()) }
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        webView.evaluateJavaScript(Self.smokeScript) { value, error in
            if let error { print("FAIL: WebKit evaluation: \(error)"); exit(1) }
            guard let json = value as? String, let data = json.data(using: .utf8),
                  let result = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { print("FAIL: missing WebKit report"); exit(1) }
            print(json)
            let failures = result["failures"] as? [String] ?? ["invalid failures"]
            guard failures.isEmpty, result["count"] as? Int == 60 else { exit(1) }
            print("PASS: 60 games loaded and exercised in native WKWebView; shell pause/resume/restart verified")
            self.testPersistence(0)
        }
    }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any],
              let id = body["id"] as? String, stories.contains(id), body["type"] as? String == "save",
              let value = body["value"], let revision = body["revision"] as? NSNumber,
              revision.doubleValue.isFinite, revision.doubleValue > 0, revision.doubleValue <= 9_007_199_254_740_991 else { return }
        guard ArcadeSaveStore.save(value, for: id, defaults: store) else { print("FAIL: native save rejected \(id)"); exit(1) }
        saves[id, default: 0] += 1
        view.evaluateJavaScript("window.ArcadeShell?.saved(\(revision.int64Value), true);", completionHandler: nil)
    }
    func testPersistence(_ index: Int) {
        guard index < stories.count else {
            store.removePersistentDomain(forName: suite)
            print("PASS: 3 stories saved through WebKit messages to native preferences, restored, and preserved on cancelled restart")
            testFullStories(); return
        }
        let id = stories[index]
        let script = """
        (()=>{
          ArcadeShell.start('\(id)', {seed:123,persistent:true});
          const root=document.getElementById('game');
          if('\(id)'==='blackout') {
            root.querySelector('[data-action="start-normal"]').click();
            root.querySelector('.survival-choice:not(:disabled)').click();
            root.querySelector('[data-action="explore-market"]').click();
          } else if('\(id)'==='signalzero') root.querySelector('[data-action="down"]').click();
          else {
            root.querySelector('[data-action="scene-clocktower"]').click();
            root.querySelector('[data-action="investigate"]').click();
          }
          return JSON.stringify(ArcadeShell.snapshot().state);
        })()
        """
        view.evaluateJavaScript(script) { value, error in
            guard error == nil, let state = value as? String else { print("FAIL: story action \(id): \(String(describing: error))"); exit(1) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                guard let saved = ArcadeSaveStore.load(id, defaults: self.store), self.saves[id, default: 0] > 0,
                      let data = try? JSONSerialization.data(withJSONObject: saved), let json = String(data: data, encoding: .utf8),
                      let expectedData = try? JSONSerialization.data(withJSONObject: state, options: .fragmentsAllowed),
                      let expected = String(data: expectedData, encoding: .utf8) else { print("FAIL: missing persisted story \(id)"); exit(1) }
                self.view.evaluateJavaScript("""
                (()=>{
                  const canonical=value=>JSON.stringify(value,(_,item)=>item&&typeof item==='object'&&!Array.isArray(item)?Object.fromEntries(Object.keys(item).sort().map(key=>[key,item[key]])):item);
                  const expected=canonical(JSON.parse(\(expected)));
                  ArcadeShell.dispose();
                  ArcadeShell.start('\(id)',{persistent:true,savedState:\(json)});
                  if(canonical(ArcadeShell.snapshot().state)!==expected) throw new Error('restored state differs');
                  ArcadeShell.restart();
                  if(document.getElementById('cancel-restart').hidden)throw new Error('restart did not confirm');
                  document.getElementById('cancel-restart').click();
                  document.getElementById('continue').click();
                  if(canonical(ArcadeShell.snapshot().state)!==expected)throw new Error('cancel lost progress');
                  const stage=document.getElementById('stage');
                  if(stage.scrollWidth>stage.clientWidth+2)throw new Error('horizontal overflow');
                  return true;
                })()
                """) { value, error in
                    guard error == nil, value as? Bool == true else { print("FAIL: story restoration \(id): \(String(describing: error))"); exit(1) }
                    print("PASS: \(id) native save/restore, \(data.count) bytes")
                    self.capture(id: id, dark: false) { self.capture(id: id, dark: true) { self.testPersistence(index + 1) } }
                }
            }
        }
    }
    func testFullStories() {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("NativeStoryScenarios.js")
        guard let script = try? String(contentsOf: file, encoding: .utf8) else { print("FAIL: missing native story scenarios"); exit(1) }
        view.evaluateJavaScript(script) { value, error in
            guard error == nil, let json = value as? String, let data = json.data(using: .utf8),
                  let result = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let failures = result["failures"] as? [String], failures.isEmpty,
                  let reports = result["reports"] as? [[String: Any]], reports.count == 3 else {
                print("FAIL: native story playthrough: \(String(describing: error)) \(String(describing: value))"); exit(1)
            }
            print(json)
            print("PASS: 3 complete campaigns won using actual DOM controls and keyboard events in macOS WebKit")
            self.testRetroGames()
        }
    }
    func testRetroGames() {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("NativeRetroScenarios.js")
        guard let script = try? String(contentsOf: file, encoding: .utf8) else { print("FAIL: missing native retro scenarios"); exit(1) }
        view.evaluateJavaScript(script) { value, error in
            guard error == nil, let json = value as? String, let data = json.data(using: .utf8),
                  let result = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                  let failures = result["failures"] as? [String], failures.isEmpty,
                  let reports = result["reports"] as? [[String: Any]], reports.count == 5 else {
                print("FAIL: native retro playthrough: \(String(describing: error)) \(String(describing: value))"); exit(1)
            }
            print(json)
            print("PASS: 5 childhood classic retro games verified with real controls in macOS WebKit")
            self.captureRetro(0)
        }
    }
    let retroIDs = ["contra", "island", "brawler", "battlecity", "plumber"]
    func captureRetro(_ index: Int) {
        guard index < retroIDs.count else { exit(0) }
        let id = retroIDs[index]
        view.evaluateJavaScript("(() => { ArcadeShell.start('\(id)', {seed:19,instructions:'童年经典 · 键盘畅玩，随时暂停'}); return true; })()") { _, error in
            guard error == nil else { print("FAIL: retro start \(id): \(error!)"); exit(1) }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.16) {
                self.view.evaluateJavaScript("(() => { const el=document.getElementById('stage'); if(el.scrollWidth>el.clientWidth+2) throw new Error('retro overflow'); return true; })()") { value, err in
                    guard err == nil, value as? Bool == true else { print("FAIL: retro layout \(id): \(String(describing: err))"); exit(1) }
                    self.capture(id: id, dark: true) {
                        if index == 0 {
                            self.capture(id: id, dark: false) { self.captureRetro(index + 1) }
                        } else {
                            self.captureRetro(index + 1)
                        }
                    }
                }
            }
        }
    }
    func capture(id: String, dark: Bool, completion: @escaping @MainActor () -> Void) {
        guard let output = ProcessInfo.processInfo.environment["WORKMATE_QA_OUTPUT"] else { completion(); return }
        view.evaluateJavaScript("document.documentElement.dataset.theme='\(dark ? "dark" : "light")'") { _, error in
            guard error == nil else { print("FAIL: snapshot theme"); exit(1) }
            self.view.takeSnapshot(with: nil) { image, error in
                guard let image, let tiff = image.tiffRepresentation, let bitmap = NSBitmapImageRep(data: tiff),
                      let png = bitmap.representation(using: .png, properties: [:]) else { print("FAIL: snapshot \(id): \(String(describing: error))"); exit(1) }
                do {
                    let directory = URL(fileURLWithPath: output, isDirectory: true)
                    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
                    try png.write(to: directory.appendingPathComponent("\(id)-\(dark ? "dark" : "light").png"))
                } catch { print("FAIL: snapshot write: \(error)"); exit(1) }
                completion()
            }
        }
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { print("FAIL: \(error)"); exit(1) }
    static let smokeScript = #"""
    (() => {
      const failures = [], ids = Arcade.ids(), reports = [];
      for (const id of ids) {
        let g;
        try {
          const root = document.createElement('div'); document.body.append(root);
          g = Arcade.createSession(id, {root, seed: 123});
          const initial = JSON.stringify(g.snapshot());
          if (!initial || initial === '{}') throw new Error('empty state');
          for (let i = 0; i < 90; i++) g.tick(1/60);
          g.key('ArrowRight', true, {preventDefault(){}}); g.tick(.05); g.key('ArrowRight', false);
          const button = root.querySelector('button:not(:disabled)'); button?.click();
          const input = root.querySelector('input');
          if (input) { input.value='test'; input.dispatchEvent(new Event('input', {bubbles:true})); }
          const canvas = root.querySelector('canvas');
          if (canvas) {
            const r=canvas.getBoundingClientRect();
            canvas.dispatchEvent(new PointerEvent('pointermove',{clientX:r.left+r.width*.6,clientY:r.top+r.height*.5}));
            canvas.dispatchEvent(new PointerEvent('pointerdown',{clientX:r.left+r.width*.6,clientY:r.top+r.height*.5}));
            canvas.dispatchEvent(new PointerEvent('pointerup',{clientX:r.left+r.width*.6,clientY:r.top+r.height*.5}));
          }
          for (let i = 0; i < 30; i++) g.tick(1/60);
          g.pause(); const frozen = JSON.stringify(g.snapshot());
          g.tick(10); g.key(' ', true); button?.click();
          if (JSON.stringify(g.snapshot()) !== frozen) throw new Error('state changes while paused');
          if (g.api.keys.size) throw new Error('held keys survive pause');
          if (!Number.isFinite(g.score)) throw new Error('invalid score');
          reports.push({id,phase:g.phase,elements:root.querySelectorAll('*').length});
          g.dispose(); if(root.children.length) throw new Error('DOM survives disposal'); root.remove();
        } catch(e) { failures.push(id+': '+e.message); g?.dispose(); }
      }
      try {
        ArcadeShell.start('snake', {seed:3, instructions:'测试方向键'});
        if(ArcadeShell.snapshot().phase!=='playing') throw new Error('shell did not start');
        ArcadeShell.pause();
        if(ArcadeShell.snapshot().phase!=='paused'||document.getElementById('overlay').hidden) throw new Error('pause overlay missing');
        ArcadeShell.resume();
        if(ArcadeShell.snapshot().phase!=='playing'||!document.getElementById('overlay').hidden) throw new Error('resume failed');
        ArcadeShell.restart(); if(ArcadeShell.snapshot().score!==0) throw new Error('restart score');
        ArcadeShell.dispose();
      } catch(e) { failures.push('shell: '+e.message); }
      failures.push(...window.qaErrors);
      return JSON.stringify({count:ids.length,failures,reports});
    })()
    """#
}

@main struct ArcadeWebKitTestMain {
    @MainActor static func main() {
        guard CommandLine.arguments.count == 2 else { print("Usage: ArcadeWebKitTests /path/to/Arcade/index.html"); exit(2) }
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        let runner = ArcadeWebKitRunner(source: URL(fileURLWithPath: CommandLine.arguments[1]))
        runner.run()
        DispatchQueue.main.asyncAfter(deadline: .now() + 45) { print("FAIL: WebKit test timed out"); exit(1) }
        withExtendedLifetime(runner) { app.run() }
    }
}
