import AppKit
import SwiftUI

private final class MiniPillPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Draggable, non-activating floating mini focus capsule (PiP timer strip).
@MainActor
final class FocusMiniPillController {
    private var panel: MiniPillPanel?
    private var hasPositioned = false

    func sync(store: WorkmateStore, enabled: Bool) {
        let active = enabled && (store.focusSession.phase == .focusing || store.focusSession.phase == .paused)
        guard active else {
            dismiss()
            return
        }
        let panel: MiniPillPanel
        if let existing = self.panel {
            panel = existing
        } else {
            panel = MiniPillPanel(
                contentRect: NSRect(x: 0, y: 0, width: 268, height: 48),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.level = .floating
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .ignoresCycle]
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.hasShadow = true
            panel.isMovableByWindowBackground = true
            panel.hidesOnDeactivate = false
            panel.isReleasedWhenClosed = false
            self.panel = panel
        }

        if panel.contentView == nil {
            panel.contentView = NSHostingView(rootView: FocusMiniPillView(store: store, onHide: { [weak self] in
                store.focusPillEnabled = false
                self?.dismiss()
            }))
        }

        if !hasPositioned {
            let screen = NSScreen.screens.first { $0.frame.contains(NSEvent.mouseLocation) } ?? NSScreen.main
            let visible = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            let x = visible.midX - 134
            let y = visible.maxY - 64
            panel.setFrame(NSRect(x: x, y: y, width: 268, height: 48), display: true)
            hasPositioned = true
        }
        panel.orderFrontRegardless()
    }

    func dismiss() {
        panel?.orderOut(nil)
    }
}

private struct FocusMiniPillView: View {
    @ObservedObject var store: WorkmateStore
    let onHide: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Circle()
                .fill(store.focusSession.phase == .focusing ? Color.teal : Color.orange)
                .frame(width: 9, height: 9)

            Text(store.focusCountdown)
                .font(.system(size: 16, weight: .bold, design: .rounded))
                .monospacedDigit()

            Text(store.activeFocusTaskTitle ?? (store.focusSession.phase == .paused ? "已暂停" : "专注中"))
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)

            Button {
                if store.focusSession.phase == .focusing { store.pauseFocus() } else { store.resumeFocus() }
            } label: {
                Image(systemName: store.focusSession.phase == .focusing ? "pause.fill" : "play.fill")
                    .font(.caption)
                    .frame(width: 24, height: 24)
            }
            .buttonStyle(.bordered)
            .controlSize(.mini)
            .help(store.focusSession.phase == .focusing ? "暂停专注" : "继续专注")

            Button {
                onHide()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }
            .buttonStyle(.plain)
            .help("隐藏悬浮条（可在设置重新开启）")
        }
        .padding(.horizontal, 14)
        .frame(width: 268, height: 48)
        .background(.regularMaterial, in: Capsule())
        .overlay(Capsule().strokeBorder(.primary.opacity(0.14)))
        .preferredColorScheme(store.appearance.colorScheme)
    }
}
