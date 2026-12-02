import AppKit
import SwiftUI

private final class EyeBreakPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
    var onEscape: (() -> Void)?

    override func cancelOperation(_ sender: Any?) {
        onEscape?()
    }

    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 {
            onEscape?()
            return
        }
        super.keyDown(with: event)
    }
}

/// LookAway-style gentle 20-second frosted-glass eye break overlay.
/// Never traps the user: Esc, skip, and +2 min snooze are always one click away.
@MainActor
final class EyeBreakOverlayController {
    private var panels: [EyeBreakPanel] = []
    private var autoCloseTask: Task<Void, Never>?
    private(set) var isPresented = false

    func show(store: WorkmateStore, isPreview: Bool = false) {
        dismiss()
        isPresented = true
        let activeScreen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
        let screens = NSScreen.screens.isEmpty ? [activeScreen].compactMap { $0 } : NSScreen.screens

        for screen in screens {
            let panel = EyeBreakPanel(
                contentRect: screen.frame,
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .screenSaver
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = false
            panel.isReleasedWhenClosed = false
            panel.onEscape = { [weak self] in self?.dismiss() }

            let isPrimary = (screen == activeScreen) || screens.count == 1
            let root = EyeBreakBackdropView(
                store: store,
                isPrimary: isPrimary,
                isPreview: isPreview,
                onComplete: { [weak self] in
                    if !isPreview { store.complete(.eyes) }
                    self?.scheduleGracefulDismiss()
                },
                onSnooze: { [weak self] in
                    if !isPreview { store.snooze(.eyes, minutes: 2) }
                    self?.dismiss()
                },
                onSkip: { [weak self] in
                    if !isPreview { store.dismissEyeBreakOverlay() }
                    self?.dismiss()
                }
            )
            panel.contentView = NSHostingView(rootView: root)
            panel.setFrame(screen.frame, display: true)
            panel.alphaValue = 0
            panel.orderFrontRegardless()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.35
                panel.animator().alphaValue = 1
            }
            panels.append(panel)
        }
    }

    private func scheduleGracefulDismiss() {
        autoCloseTask?.cancel()
        autoCloseTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: 1_400_000_000)
            self?.dismiss()
        }
    }

    func dismiss() {
        autoCloseTask?.cancel()
        autoCloseTask = nil
        isPresented = false
        for panel in panels {
            panel.orderOut(nil)
        }
        panels.removeAll()
    }
}

private struct BlurBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .fullScreenUI
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }
    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {}
}

private struct EyeBreakBackdropView: View {
    @ObservedObject var store: WorkmateStore
    let isPrimary: Bool
    let isPreview: Bool
    let onComplete: () -> Void
    let onSnooze: () -> Void
    let onSkip: () -> Void

    @State private var startedAt = Date()
    @State private var completed = false
    private let duration: Double = 20

    var body: some View {
        ZStack {
            BlurBackground().ignoresSafeArea()
            Color.black.opacity(store.appearance == .light ? 0.16 : 0.42).ignoresSafeArea()

            if isPrimary {
                TimelineView(.periodic(from: startedAt, by: 0.25)) { context in
                    let elapsed = max(0, context.date.timeIntervalSince(startedAt))
                    let remaining = max(0, Int(ceil(duration - elapsed)))
                    let progress = min(1, elapsed / duration)

                    VStack(spacing: 24) {
                        Label(isPreview ? "20-20-20 护眼柔光屏 · 预览" : "20-20-20 护眼时光", systemImage: "eye.fill")
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.teal)
                            .padding(.horizontal, 14).padding(.vertical, 6)
                            .background(.teal.opacity(0.14), in: Capsule())

                        ZStack {
                            Circle().stroke(.primary.opacity(0.12), lineWidth: 10)
                            Circle()
                                .trim(from: 0, to: progress)
                                .stroke(Color.teal, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                                .rotationEffect(.degrees(-90))
                            VStack(spacing: 4) {
                                if completed || remaining == 0 {
                                    Image(systemName: "checkmark").font(.system(size: 40, weight: .semibold)).foregroundStyle(.teal)
                                } else {
                                    Text("\(remaining)").font(.system(size: 52, weight: .semibold, design: .rounded)).monospacedDigit()
                                    Text("秒").font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                        .frame(width: 156, height: 156)

                        VStack(spacing: 8) {
                            Text(remaining == 0 ? "眼睛舒服一点了吗？" : store.persona.eyeOverlayHeadline)
                                .font(.system(size: 28, weight: .semibold, design: .rounded))
                            Text(remaining == 0 ? (isPreview ? "预览结束，正式护眼提醒也会像这样温柔出现。" : "已完成一次 20 秒远眺，已为你记录。") : store.persona.eyeOverlaySubtitle)
                                .font(.system(size: 15)).foregroundStyle(.secondary)
                        }

                        HStack(spacing: 14) {
                            if remaining > 0 {
                                Button("延后 2 分钟") { onSnooze() }.buttonStyle(.bordered).controlSize(.large)
                                Button("跳过本次 (Esc)") { onSkip() }.buttonStyle(.bordered).controlSize(.large)
                            } else {
                                Button("回到工作") { onSkip() }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)
                            }
                        }
                    }
                    .padding(42)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 28))
                    .overlay(RoundedRectangle(cornerRadius: 28).strokeBorder(.primary.opacity(0.12)))
                    .shadow(color: .black.opacity(0.24), radius: 34, y: 12)
                    .onChange(of: remaining) { _, newValue in
                        if newValue == 0 && !completed {
                            completed = true
                            if store.soundEnabled { NSSound(named: "Glass")?.play() }
                            onComplete()
                        }
                    }
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "eye").font(.system(size: 32)).foregroundStyle(.teal.opacity(0.85))
                    Text("让眼睛远眺片刻").font(.title3.weight(.medium)).foregroundStyle(.secondary)
                }
            }
        }
        .preferredColorScheme(store.appearance.colorScheme)
    }
}
