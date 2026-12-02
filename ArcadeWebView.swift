import AppKit
import Combine
import SwiftUI
import WebKit

@MainActor
final class ArcadeWebModel: ObservableObject {
    @Published var error: String?
    weak var webView: WKWebView?
    var close: (() -> Void)?
    func pause() { webView?.evaluateJavaScript("window.ArcadeShell?.pause()", completionHandler: nil) }
}

struct ArcadeGameRoom: View {
    let game: ArcadeGame
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @StateObject private var model = ArcadeWebModel()
    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(game.icon).font(.title)
                VStack(alignment: .leading, spacing: 3) {
                    Text(game.title).font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text(game.supportsSave ? "\(game.category) · 自动保存 · 随时续玩" : "\(game.category) · 离线小游戏").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { model.pause(); dismiss() } label: { Label("返回游戏厅", systemImage: "xmark") }
                    .buttonStyle(.bordered).accessibilityIdentifier("arcade.close")
            }.padding(.horizontal, 24).padding(.vertical, 16)
            Divider()
            if let error = model.error {
                ContentUnavailableView("游戏加载遇到问题", systemImage: "exclamationmark.triangle", description: Text(error))
            } else {
                ArcadeWebView(game: game, model: model, dark: colorScheme == .dark)
            }
        }
        .frame(width: 850, height: 730).background(Color(nsColor: .windowBackgroundColor))
        .onAppear { model.close = { dismiss() } }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in model.pause() }
        .onReceive(NotificationCenter.default.publisher(for: NSWindow.didResignKeyNotification)) { note in
            if let window = note.object as? NSWindow, window === model.webView?.window { model.pause() }
        }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)) { _ in model.pause() }
        .onDisappear { model.pause(); model.close = nil }
    }
}

private struct ArcadeWebView: NSViewRepresentable {
    let game: ArcadeGame
    @ObservedObject var model: ArcadeWebModel
    let dark: Bool

    func makeCoordinator() -> Coordinator { Coordinator(game: game, model: model) }
    func makeNSView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.websiteDataStore = .nonPersistent()
        config.preferences.javaScriptCanOpenWindowsAutomatically = false
        config.userContentController.add(WeakArcadeHandler(context.coordinator), name: "arcade")
        let view = WKWebView(frame: .zero, configuration: config)
        view.navigationDelegate = context.coordinator
        view.allowsBackForwardNavigationGestures = false
        view.underPageBackgroundColor = .windowBackgroundColor
        model.webView = view
        context.coordinator.dark = dark
        guard let url = Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Arcade") else {
            DispatchQueue.main.async { model.error = "缺少本地游戏资源，请重新安装 Workmate。" }; return view
        }
        context.coordinator.resourceDirectory = url.deletingLastPathComponent().standardizedFileURL
        view.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        return view
    }
    func updateNSView(_ view: WKWebView, context: Context) {
        context.coordinator.dark = dark
        view.evaluateJavaScript("document.documentElement.dataset.theme = '\(dark ? "dark" : "light")'", completionHandler: nil)
    }
    static func dismantleNSView(_ view: WKWebView, coordinator: Coordinator) {
        view.evaluateJavaScript("window.ArcadeShell?.dispose()", completionHandler: nil)
        view.stopLoading(); view.navigationDelegate = nil
        view.configuration.userContentController.removeScriptMessageHandler(forName: "arcade")
        coordinator.model.webView = nil
    }

    @MainActor final class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        let game: ArcadeGame
        let model: ArcadeWebModel
        var resourceDirectory: URL?
        var dark = false
        init(game: ArcadeGame, model: ArcadeWebModel) { self.game = game; self.model = model }
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            var options: [String: Any] = ["best": UserDefaults.standard.integer(forKey: game.bestKey), "instructions": game.instructions, "persistent": game.supportsSave]
            if let saved = ArcadeSaveStore.load(game.id) { options["savedState"] = saved }
            guard let idData = try? JSONSerialization.data(withJSONObject: game.id, options: .fragmentsAllowed),
                  let id = String(data: idData, encoding: .utf8),
                  let data = try? JSONSerialization.data(withJSONObject: options), let json = String(data: data, encoding: .utf8) else {
                model.error = "游戏配置无法读取。"; return
            }
            webView.evaluateJavaScript("document.documentElement.dataset.theme = '\(dark ? "dark" : "light")'; window.ArcadeShell.start(\(id), \(json));") { [weak self] _, error in
                if let error { self?.model.error = error.localizedDescription }
                else if NSApp.isActive, let window = webView.window, window.isKeyWindow { window.makeFirstResponder(webView) }
                else { self?.model.pause() }
            }
        }
        func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction, decisionHandler: @escaping (WKNavigationActionPolicy) -> Void) {
            guard let url = action.request.url, let directory = resourceDirectory, url.isFileURL,
                  url.standardizedFileURL.path.hasPrefix(directory.path + "/"), action.targetFrame?.isMainFrame == true else {
                decisionHandler(.cancel); return
            }
            decisionHandler(.allow)
        }
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { model.error = error.localizedDescription }
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { model.error = error.localizedDescription }
        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) { model.error = "游戏进程已停止，请返回游戏厅后重新打开。" }
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.frameInfo.isMainFrame, let body = message.body as? [String: Any],
                  body["id"] as? String == game.id, let type = body["type"] as? String else { return }
            switch type {
            case "save":
                guard let value = body["value"], let revision = body["revision"] as? NSNumber,
                      revision.doubleValue.isFinite, revision.doubleValue > 0, revision.doubleValue <= 9_007_199_254_740_991 else { return }
                let saved = ArcadeSaveStore.save(value, for: game.id)
                model.webView?.evaluateJavaScript("window.ArcadeShell?.saved(\(revision.int64Value), \(saved ? "true" : "false"));", completionHandler: nil)
            case "score":
                guard let value = body["value"] as? NSNumber, value.doubleValue.isFinite, value.doubleValue >= 0, value.doubleValue <= 1_000_000_000 else { return }
                let score = value.intValue
                if score > UserDefaults.standard.integer(forKey: game.bestKey) { UserDefaults.standard.set(score, forKey: game.bestKey) }
            case "close": model.close?()
            case "error": model.error = body["message"] as? String ?? "游戏遇到了错误。"
            default: break
            }
        }
    }
}

@MainActor private final class WeakArcadeHandler: NSObject, WKScriptMessageHandler {
    weak var delegate: (any WKScriptMessageHandler)?
    init(_ delegate: any WKScriptMessageHandler) { self.delegate = delegate }
    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        delegate?.userContentController(userContentController, didReceive: message)
    }
}
