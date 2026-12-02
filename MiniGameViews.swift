import AppKit
import Combine
import SwiftUI

enum MiniGame: String, Identifiable, CaseIterable {
    case blocks, adventure
    var id: String { rawValue }
    var title: String { self == .blocks ? "方块消除" : "林间小冒险" }
    var subtitle: String { self == .blocks ? "转一转，落下去，让思绪重新排列。" : "跳过溪流，收集叶子，走到森林的另一边。" }
    var symbol: String { self == .blocks ? "square.grid.3x3.fill" : "leaf.fill" }
    var tint: Color { self == .blocks ? .indigo : .teal }
}

struct MiniGameRoom: View {
    let game: MiniGame
    @Environment(\.dismiss) private var dismiss
    @State private var blocks = FallingBlocksGame()
    @State private var adventure = MeadowAdventure()
    @State private var lastFrame = ProcessInfo.processInfo.systemUptime
    @State private var breakClock = MiniGameBreakClock()
    @State private var focusRequest = 0
    @State private var heldKeys: Set<UInt16> = []
    @State private var pulseDirection = 0
    @State private var pointerDirection = 0
    @State private var pulseUntil = 0.0
    @AppStorage("workmate.games.blocks.best") private var blocksBest = 0
    @AppStorage("workmate.games.adventure.bestLeaves") private var adventureBest = 0
    private let frames = Timer.publish(every: 1.0 / 60, on: .main, in: .common).autoconnect()

    private var playing: Bool { game == .blocks ? blocks.phase == .playing : adventure.phase == .playing }
    private var ready: Bool { game == .blocks ? blocks.phase == .ready : adventure.phase == .ready }
    private var paused: Bool { game == .blocks ? blocks.phase == .paused : adventure.phase == .paused }
    private var finished: Bool { game == .blocks ? blocks.phase == .gameOver : adventure.phase == .gameOver || adventure.phase == .won }
    private var breakDue: Bool { breakClock.isDue }

    var body: some View {
        VStack(spacing: 18) {
            HStack(spacing: 12) {
                Image(systemName: game.symbol).font(.title2).foregroundStyle(game.tint)
                VStack(alignment: .leading, spacing: 3) {
                    Text(game.title).font(.system(size: 20, weight: .semibold, design: .rounded))
                    Text("\(sessionStatus) · 切换应用自动暂停").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { pause(); dismiss() } label: { Label("返回游戏厅", systemImage: "xmark") }
                    .buttonStyle(.bordered).accessibilityIdentifier("games.close")
            }
            Group {
                if game == .blocks { blocksWorkspace } else { adventureWorkspace }
            }.frame(maxHeight: .infinity)
            HStack(spacing: 8) {
                Image(systemName: "leaf").foregroundStyle(.teal)
                Text("小游戏也是屏幕时间。结束后，看看远处，活动一下。").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text("本局 \(clockText(breakClock.elapsed))").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
            }
        }
        .padding(24).frame(width: 820, height: 660)
        .background(Color(nsColor: .windowBackgroundColor))
        .background {
            GameKeyboardCapture(focusRequest: focusRequest, keyDown: handleKeyDown, keyUp: handleKeyUp, lostFocus: pause, lostInput: clearInput)
                .frame(width: 1, height: 1)
        }
        .onReceive(frames) { _ in tick() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didResignActiveNotification)) { _ in pause() }
        .onReceive(NSWorkspace.shared.notificationCenter.publisher(for: NSWorkspace.willSleepNotification)) { _ in pause() }
        .onDisappear { pause() }
        .onChange(of: blocks.score) { _, score in blocksBest = max(blocksBest, score) }
        .onChange(of: adventure.collected) { _, count in adventureBest = max(adventureBest, count) }
    }

    private var blocksWorkspace: some View {
        HStack(alignment: .center, spacing: 34) {
            FallingBlocksBoard(game: blocks)
                .frame(width: 220, height: 440)
                .overlay { if !playing { gameOverlay } }
                .onTapGesture { focusRequest += 1 }
            VStack(alignment: .leading, spacing: 17) {
                HStack(spacing: 24) { metric("得分", "\(blocks.score)"); metric("最高分", "\(blocksBest)") }
                HStack(spacing: 24) { metric("已消除", "\(blocks.clearedLines) 行"); metric("等级", "\(blocks.level)") }
                HStack(spacing: 14) {
                    Text("下一块").font(.caption).foregroundStyle(.secondary)
                    BlockPiecePreview(piece: blocks.nextPiece).frame(width: 88, height: 44)
                }
                Divider()
                VStack(alignment: .leading, spacing: 7) {
                    Text("操作方法").font(.callout.weight(.semibold))
                    Text("← → 移动    ↑ 旋转\n↓ 加速下落    空格 直接落下\nP / Esc 暂停，P 继续")
                        .font(.caption).foregroundStyle(.secondary).lineSpacing(4)
                    Text("填满一整行即可消除；虚线方块是预计落点。").font(.caption).foregroundStyle(.secondary)
                }
                HStack(spacing: 8) {
                    gameButton("左移", "arrow.left") { blocks.move(-1) }
                    gameButton("旋转", "arrow.clockwise") { blocks.rotate() }
                    gameButton("右移", "arrow.right") { blocks.move(1) }
                    gameButton("加速下落", "arrow.down") { blocks.softDrop() }
                }.disabled(!playing)
                Button("直接落下（空格）") { blocks.hardDrop(); focusRequest += 1 }.buttonStyle(.bordered).disabled(!playing)
                sessionControls
            }.frame(width: 300, alignment: .leading)
        }.frame(maxWidth: .infinity)
    }

    private var adventureWorkspace: some View {
        VStack(spacing: 14) {
            HStack(spacing: 18) {
                Label("叶子 \(adventure.collected) / \(adventure.totalTokens)", systemImage: "leaf.fill").foregroundStyle(.teal)
                Label("生命 \(adventure.lives)", systemImage: "heart.fill").foregroundStyle(.pink)
                Spacer()
                Text("收集至少 \(adventure.requiredTokens) 片叶子，到达终点旗帜").foregroundStyle(.secondary)
            }.font(.callout.weight(.medium))
            MeadowAdventureBoard(game: adventure)
                .aspectRatio(2, contentMode: .fit)
                .overlay { if !playing { gameOverlay } }
                .onTapGesture { focusRequest += 1 }
            HStack(spacing: 8) {
                directionButton(-1)
                gameButton("跳跃", "arrow.up") { adventure.jump() }.disabled(!playing)
                directionButton(1)
                Text("方向键 / A D 移动 · 空格跳跃\n也可按住屏幕箭头移动").font(.caption).foregroundStyle(.secondary)
                Spacer()
                sessionControls
            }
        }
    }

    private var sessionControls: some View {
        HStack(spacing: 10) {
            Button { primaryAction() } label: {
                Label(ready || finished ? "开始游戏" : playing ? "暂停" : "继续", systemImage: playing ? "pause.fill" : "play.fill")
            }.buttonStyle(.borderedProminent).tint(game.tint).disabled(breakDue)
            if !ready { Button("重开") { start() }.buttonStyle(.bordered) }
        }
    }

    private var gameOverlay: some View {
        VStack(spacing: 11) {
            Image(systemName: overlaySymbol).font(.system(size: 27)).foregroundStyle(game.tint)
            Text(overlayTitle).font(.system(size: 19, weight: .semibold, design: .rounded))
            Text(overlayDetail).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if breakDue {
                Button("结束，去活动一下") { dismiss() }.buttonStyle(.borderedProminent).tint(.teal)
                Button("再玩 1 分钟") { breakClock.extendOneMinute(); resume() }.buttonStyle(.bordered)
            } else {
                Button(ready ? "开始" : paused ? "继续游戏" : "再玩一局") { primaryAction() }
                    .buttonStyle(.borderedProminent).tint(game.tint)
            }
        }
        .padding(18).frame(width: game == .blocks ? 184 : 280)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16))
        .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(.primary.opacity(0.08)))
    }

    private var sessionStatus: String {
        if breakDue { return "休息时间到了" }
        if ready { return "准备好，轻松玩一会儿" }
        if paused { return "本局已暂停" }
        if finished { return "本局已结束" }
        return "\(clockText(breakClock.remaining)) 后提醒休息"
    }
    private var overlayTitle: String {
        if breakDue { return "起来走走吧" }
        if ready { return game == .blocks ? "准备好了吗？" : "一段轻松的小旅程" }
        if paused { return "游戏已暂停" }
        if game == .adventure && adventure.phase == .won { return "到达森林终点！" }
        return "本局结束"
    }
    private var overlaySymbol: String { breakDue ? "figure.walk" : paused ? "pause.circle" : game == .adventure && adventure.phase == .won ? "flag.checkered" : game.symbol }
    private var overlayDetail: String {
        if breakDue { return "已经玩了一会儿，给眼睛和身体一个短休息。" }
        if ready { return game == .blocks ? "左右移动、向上旋转。填满一行，轻松消除。" : "收集叶子，跳过溪流和石头。带着 5 片叶子走到终点。" }
        if paused { return "准备好后继续，进度留在这里。" }
        return game == .blocks ? "本局得分 \(blocks.score)\n最高分 \(blocksBest)" : "收集了 \(adventure.collected) 片叶子，用时 \(clockText(adventure.elapsed))。"
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(size: 23, weight: .semibold, design: .rounded)).monospacedDigit()
        }.frame(minWidth: 92, alignment: .leading)
    }
    private func gameButton(_ title: String, _ symbol: String, action: @escaping () -> Void) -> some View {
        Button { action(); focusRequest += 1 } label: { Image(systemName: symbol).frame(width: 26, height: 20) }
            .buttonStyle(.bordered).help(title).accessibilityLabel(title)
    }
    private func directionButton(_ direction: Int) -> some View {
        HoldDirectionButton(direction: direction, enabled: playing) { held in
            pointerDirection = held && playing ? direction : 0
        } tap: { pulse(direction) }
    }
    private func clockText(_ seconds: Double) -> String {
        let value = max(0, Int(ceil(seconds)))
        return String(format: "%02d:%02d", value / 60, value % 60)
    }
    private func start() {
        if game == .blocks { blocks.start() } else { adventure.start() }
        breakClock.reset()
        clearInput(); lastFrame = ProcessInfo.processInfo.systemUptime; focusRequest += 1
    }
    private func pause() {
        blocks.pause(); adventure.pause(); clearInput()
    }
    private func resume() {
        guard !breakDue else { return }
        blocks.resume(); adventure.resume(); clearInput()
        lastFrame = ProcessInfo.processInfo.systemUptime; focusRequest += 1
    }
    private func primaryAction() {
        if ready || finished { start() } else if playing { pause() } else { resume() }
    }
    private func clearInput() { heldKeys.removeAll(); pulseDirection = 0; pointerDirection = 0; adventure.setHorizontal(0) }
    private func pulse(_ direction: Int) {
        guard playing else { return }
        pulseDirection = direction; pulseUntil = ProcessInfo.processInfo.systemUptime + 0.18
    }
    private func tick() {
        guard playing else { return }
        let now = ProcessInfo.processInfo.systemUptime
        let elapsed = max(0, now - lastFrame); lastFrame = now
        let delta = min(0.05, elapsed)
        breakClock.advance(by: elapsed, playing: true)
        if breakDue { pause(); return }
        if game == .blocks { blocks.advance(by: delta) } else {
            let left = !heldKeys.isDisjoint(with: [123, 0])
            let right = !heldKeys.isDisjoint(with: [124, 2])
            let direction = left == right ? 0 : left ? -1 : 1
            let pointer = pointerDirection != 0 ? pointerDirection : now < pulseUntil ? pulseDirection : 0
            adventure.setHorizontal(direction == 0 && !left ? pointer : direction)
            adventure.advance(by: delta)
        }
        if finished { clearInput() }
    }
    private func handleKeyDown(_ code: UInt16, _ repeated: Bool) -> Bool {
        if code == 35 { if !repeated && !ready && !finished { primaryAction() }; return true }
        if code == 53 { pause(); return true }
        let gameKeys: Set<UInt16> = [123, 124, 125, 126, 49, 0, 2, 13, 1]
        guard gameKeys.contains(code) else { return false }
        guard playing else { return true }
        if game == .blocks {
            switch code {
            case 123, 0: blocks.move(-1)
            case 124, 2: blocks.move(1)
            case 126, 13: if !repeated { blocks.rotate() }
            case 125, 1: blocks.softDrop()
            case 49: if !repeated { blocks.hardDrop() }
            default: break
            }
        } else {
            heldKeys.insert(code)
            if [49, 126, 13].contains(code) && !repeated { adventure.jump() }
        }
        return true
    }
    private func handleKeyUp(_ code: UInt16) { heldKeys.remove(code) }
}

private struct HoldDirectionButton: View {
    let direction: Int
    let enabled: Bool
    let hold: (Bool) -> Void
    let tap: () -> Void
    @State private var held = false
    @State private var pressedAt = 0.0
    var body: some View {
        Image(systemName: direction < 0 ? "arrow.left" : "arrow.right")
            .frame(width: 42, height: 31)
            .foregroundStyle(enabled ? Color.primary : Color.secondary)
            .background(held ? Color.teal.opacity(0.18) : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.15)))
            .contentShape(RoundedRectangle(cornerRadius: 6))
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in
                guard enabled, !held else { return }
                held = true; pressedAt = ProcessInfo.processInfo.systemUptime; hold(true)
            }.onEnded { _ in
                let short = ProcessInfo.processInfo.systemUptime - pressedAt < 0.12
                held = false; hold(false)
                if enabled && short { tap() }
            })
            .onChange(of: enabled) { _, active in if !active { held = false; hold(false) } }
            .onDisappear { hold(false) }
            .disabled(!enabled)
            .accessibilityLabel(direction < 0 ? "向左移动，按住持续行走" : "向右移动，按住持续行走")
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { if enabled { tap() } }
            .help("按住持续移动，点按短走")
    }
}

/// Keyboard events belong to the sheet, never to the parent page's scroll view.
private struct GameKeyboardCapture: NSViewRepresentable {
    var focusRequest: Int
    var keyDown: (UInt16, Bool) -> Bool
    var keyUp: (UInt16) -> Void
    var lostFocus: () -> Void
    var lostInput: () -> Void

    func makeNSView(context: Context) -> GameKeyView { GameKeyView() }
    func updateNSView(_ view: GameKeyView, context: Context) {
        view.onKeyDown = keyDown; view.onKeyUp = keyUp; view.onLostFocus = lostFocus; view.onLostInput = lostInput
        if view.focusRequest != focusRequest {
            view.focusRequest = focusRequest
            DispatchQueue.main.async { [weak view] in
                guard let view, let window = view.window, window.isKeyWindow else { return }
                window.makeFirstResponder(view)
            }
        }
    }
    final class GameKeyView: NSView {
        var focusRequest = -1
        var onKeyDown: ((UInt16, Bool) -> Bool)?
        var onKeyUp: ((UInt16) -> Void)?
        var onLostFocus: (() -> Void)?
        var onLostInput: (() -> Void)?
        override var acceptsFirstResponder: Bool { true }
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            NotificationCenter.default.removeObserver(self)
            if let window {
                NotificationCenter.default.addObserver(self, selector: #selector(windowResigned), name: NSWindow.didResignKeyNotification, object: window)
            }
        }
        @objc private func windowResigned(_ note: Notification) { onLostFocus?() }
        override func resignFirstResponder() -> Bool { onLostInput?(); return super.resignFirstResponder() }
        override func keyDown(with event: NSEvent) {
            if event.modifierFlags.intersection([.command, .control, .option]).isEmpty, onKeyDown?(event.keyCode, event.isARepeat) == true { return }
            super.keyDown(with: event)
        }
        override func keyUp(with event: NSEvent) { onKeyUp?(event.keyCode) }
        deinit { NotificationCenter.default.removeObserver(self) }
    }
}
