import SwiftUI

struct FocusWorkspaceView: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var selectedMinutes = 25
    @State private var selectedGuide: BreakGuide?
    @State private var confirmingCancel = false

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 7) {
                Text("认真做一件事，也认真休息。")
                    .font(.system(size: 18, weight: .semibold))
                Text("专注期间暂缓健康提醒，结束后再给自己一点恢复的时间。")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            focusCard
            DailyPrioritiesCard(compact: true)
            AmbientMixerCard()
            BreakGuideGallery()
        }
        .confirmationDialog("结束这次专注？", isPresented: $confirmingCancel, titleVisibility: .visible) {
            Button("结束本次专注", role: .destructive) { store.cancelFocus() }
            Button("继续专注", role: .cancel) {}
        } message: {
            Text("未完成的专注不会计入记录。")
        }
        .sheet(item: $selectedGuide) { guide in
            GuidedBreakView(guide: guide).environmentObject(store)
        }
    }

    private var focusCard: some View {
        VStack(alignment: .leading, spacing: 24) {
            HStack {
                Label(phaseTitle, systemImage: phaseSymbol)
                    .font(.system(size: 14, weight: .semibold)).foregroundStyle(.teal)
                Spacer()
                if store.focusSession.phase == .focusing {
                    Label("健康提醒已暂缓", systemImage: "bell.slash")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 30) {
                    countdown
                    timerControls.frame(minWidth: 270, maxWidth: .infinity, alignment: .leading)
                }
                VStack(alignment: .leading, spacing: 24) {
                    countdown.frame(maxWidth: .infinity)
                    timerControls
                }
            }
        }
        .padding(26)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 18))
        .overlay(RoundedRectangle(cornerRadius: 18).strokeBorder(Color.teal.opacity(0.15)))
    }

    private var countdown: some View {
        ZStack {
            Circle().stroke(Color.teal.opacity(0.1), lineWidth: 9)
            Circle()
                .trim(from: 0, to: ringProgress)
                .stroke(Color.teal, style: StrokeStyle(lineWidth: 9, lineCap: .round))
                .rotationEffect(.degrees(-90))
            VStack(spacing: 6) {
                Text(countdownText)
                    .font(.system(size: 37, weight: .semibold, design: .rounded)).monospacedDigit()
                Text(store.focusSession.phase == .idle ? "为自己留一段时间" : phaseTitle)
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(width: 184, height: 184)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("专注倒计时")
        .accessibilityValue(countdownText)
    }

    @ViewBuilder
    private var timerControls: some View {
        VStack(alignment: .leading, spacing: 16) {
            switch store.focusSession.phase {
            case .idle:
                Text("这段时间，交给最重要的事。")
                    .font(.system(size: 19, weight: .semibold))
                if let taskTitle = store.activeFocusTaskTitle {
                    Label("绑定任务：\(taskTitle)", systemImage: "target")
                        .font(.caption.weight(.medium)).foregroundStyle(.teal)
                }
                Picker("专注时长", selection: $selectedMinutes) {
                    ForEach([25, 45, 60], id: \.self) { minutes in
                        Text("\(minutes) 分钟").tag(minutes)
                    }
                    Text("1 分钟体验").tag(1)
                }
                .pickerStyle(.menu).frame(maxWidth: 245, alignment: .leading)
                Button { store.startFocus(minutes: selectedMinutes) } label: {
                    Label("开始专注", systemImage: "play.fill")
                }
                .buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)
                Text("专注完成后才会计入统计；你可以随时暂停或结束。")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            case .focusing:
                Text(store.activeFocusTaskTitle ?? "慢慢来，一次只做一件事。")
                    .font(.system(size: 19, weight: .semibold))
                Text("喝水和活动提醒会等一会儿，不用担心错过。")
                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button { store.pauseFocus() } label: {
                        Label("暂停专注", systemImage: "pause.fill")
                    }.buttonStyle(.borderedProminent).tint(.teal)
                    Button("结束") { confirmingCancel = true }.buttonStyle(.bordered)
                }.controlSize(.large)
            case .paused:
                Text("暂停一下，也没关系。")
                    .font(.system(size: 19, weight: .semibold))
                Text("准备好再回来，倒计时会从这里继续。")
                    .font(.subheadline).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button { store.resumeFocus() } label: {
                        Label("继续专注", systemImage: "play.fill")
                    }.buttonStyle(.borderedProminent).tint(.teal)
                    Button("结束") { confirmingCancel = true }.buttonStyle(.bordered)
                }.controlSize(.large)
            case .finished:
                Text("做得不错，这段专注已经记下。")
                    .font(.system(size: 19, weight: .semibold))
                Text("先看看远处，给眼睛留 20 秒休息时间。")
                    .font(.subheadline).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 10) {
                    Button("休息一下") {
                        store.finishFocusRest()
                        selectedGuide = .eyes
                    }.buttonStyle(.borderedProminent).tint(.teal)
                    Button("完成，回到计划") { store.finishFocusRest() }.buttonStyle(.bordered)
                }.controlSize(.large)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var phaseTitle: String {
        switch store.focusSession.phase {
        case .idle: "专注时光"
        case .focusing: "正在专注"
        case .paused: "专注已暂停"
        case .finished: "本次专注完成"
        }
    }
    private var phaseSymbol: String {
        switch store.focusSession.phase {
        case .idle: "timer"
        case .focusing: "leaf"
        case .paused: "pause.circle"
        case .finished: "checkmark.circle"
        }
    }
    private var countdownText: String {
        let seconds = store.focusSession.phase == .idle ? selectedMinutes * 60 : store.focusSession.remainingSeconds(at: store.now)
        return String(format: "%02d:%02d", max(0, seconds) / 60, max(0, seconds) % 60)
    }
    private var ringProgress: Double {
        store.focusSession.phase == .idle ? 1 : min(1, max(0, store.focusSession.progress(at: store.now)))
    }
}

/// A short entry point on Today; full timer controls live in the focus workspace.
struct CompactFocusCard: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        HStack(spacing: 15) {
            Image(systemName: store.focusSession.phase == .finished ? "checkmark.circle.fill" : "timer")
                .font(.system(size: 25)).foregroundStyle(.teal).frame(width: 38)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 14, weight: .semibold))
                Text(subtitle).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            switch store.focusSession.phase {
            case .idle:
                Button("专注 25 分钟") { store.startFocus(minutes: 25) }
                    .buttonStyle(.borderedProminent).tint(.teal)
            case .focusing:
                Button("暂停") { store.pauseFocus() }.buttonStyle(.bordered)
            case .paused:
                Button("继续") { store.resumeFocus() }.buttonStyle(.borderedProminent).tint(.teal)
            case .finished:
                Button("完成，休息一下") { store.finishFocusRest() }.buttonStyle(.bordered).tint(.teal)
            }
        }
        .padding(18)
        .background(Color.teal.opacity(0.07), in: RoundedRectangle(cornerRadius: 12))
    }

    private var title: String {
        switch store.focusSession.phase {
        case .idle: "给自己一段不被打扰的时间"
        case .focusing: "正在专注 · \(remaining)"
        case .paused: "专注已暂停 · \(remaining)"
        case .finished: "本次专注完成"
        }
    }
    private var subtitle: String {
        switch store.focusSession.phase {
        case .idle: store.activeFocusTaskTitle.map { "待聚焦：\($0)" } ?? "一次只做一件事，完成后记得休息"
        case .focusing: store.activeFocusTaskTitle.map { "正在推进：\($0)" } ?? "专注期间暂缓健康提醒"
        case .paused: "准备好后继续"
        case .finished: "这段时间已记入活动记录"
        }
    }
    private var remaining: String {
        let seconds = max(0, store.focusSession.remainingSeconds(at: store.now))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

struct BreakGuideGallery: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var selectedGuide: BreakGuide?
    private let columns = [GridItem(.adaptive(minimum: 175), spacing: 14)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 5) {
                    Text("跟着做，放松一下").font(.system(size: 17, weight: .semibold))
                    Text("选一个适合现在的短休息。完成计时后，可以为自己记一次。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button { store.previewEyeBreakOverlay() } label: {
                    Label("20 秒护眼柔光屏", systemImage: "eye.fill")
                }.buttonStyle(.bordered).tint(.purple).controlSize(.small)
            }
            LazyVGrid(columns: columns, alignment: .leading, spacing: 14) {
                ForEach(BreakGuide.allCases) { guide in
                    Button { selectedGuide = guide } label: {
                        VStack(alignment: .leading, spacing: 11) {
                            HStack {
                                Image(systemName: guide.symbol).font(.system(size: 22)).foregroundStyle(guide.tint)
                                Spacer()
                                Text(guide.durationText).font(.caption).foregroundStyle(.secondary)
                            }
                            Text(guide.title).font(.system(size: 14, weight: .semibold)).foregroundStyle(.primary)
                            Text(guide.summary).font(.caption).foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true).frame(minHeight: 34, alignment: .topLeading)
                            Label("开始", systemImage: "play.circle").font(.caption.weight(.medium)).foregroundStyle(guide.tint)
                        }
                        .padding(17).frame(maxWidth: .infinity, alignment: .leading)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                        .contentShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain).accessibilityLabel("\(guide.title)，\(guide.durationText)，开始")
                }
            }
        }
        .sheet(item: $selectedGuide) { guide in
            GuidedBreakView(guide: guide).environmentObject(store)
        }
    }
}

enum BreakGuide: String, Identifiable, CaseIterable {
    case eyes, shoulders, breathing
    var id: String { rawValue }
    var title: String {
        switch self { case .eyes: "看看远处"; case .shoulders: "舒展肩背"; case .breathing: "慢慢呼吸" }
    }
    var symbol: String {
        switch self { case .eyes: "eye"; case .shoulders: "figure.flexibility"; case .breathing: "wind" }
    }
    var duration: Int { self == .eyes ? 20 : 60 }
    var durationText: String { self == .eyes ? "20 秒" : "1 分钟" }
    var tint: Color {
        switch self { case .eyes: .purple; case .shoulders: .orange; case .breathing: .teal }
    }
    var kind: ReminderKind { self == .eyes ? .eyes : .movement }
    var summary: String {
        switch self {
        case .eyes: "暂时离开屏幕，让视线落在远处。"
        case .shoulders: "放下双手，轻轻舒展肩膀和上背。"
        case .breathing: "放慢一下节奏，跟随舒适的呼吸。"
        }
    }
    var steps: [String] {
        switch self {
        case .eyes:
            ["看向窗外或房间远处，放松视线。", "自然眨眼，继续看看远处。"]
        case .shoulders:
            ["双脚平稳落地，双手放松，轻轻抬起再放下肩膀。", "缓缓向后展开肩膀，让上背自然舒展。", "放松双臂，按自己的节奏轻轻活动身体。"]
        case .breathing:
            ["坐得舒适一些，让肩膀自然放松。", "轻轻吸气，再缓缓呼气，不必屏住呼吸。", "保持自然舒适的节奏，把注意力带回当下。"]
        }
    }
}

struct GuidedBreakView: View {
    let guide: BreakGuide
    @EnvironmentObject private var store: WorkmateStore
    @Environment(\.dismiss) private var dismiss
    @State private var startedAt = Date()
    @State private var recorded = false

    var body: some View {
        TimelineView(.periodic(from: startedAt, by: 1)) { context in
            let elapsed = max(0, context.date.timeIntervalSince(startedAt))
            let remaining = max(0, guide.duration - Int(elapsed))
            let step = min(guide.steps.count - 1, Int(elapsed / Double(guide.duration) * Double(guide.steps.count)))
            VStack(spacing: 22) {
                HStack {
                    Label("给自己的小休息", systemImage: "leaf").font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    Spacer()
                    Button { dismiss() } label: { Image(systemName: "xmark").frame(width: 24, height: 24) }
                        .buttonStyle(.plain).foregroundStyle(.secondary).accessibilityLabel("关闭休息引导")
                }
                ZStack {
                    Circle().fill(guide.tint.opacity(0.1)).frame(width: 110, height: 110)
                    Image(systemName: remaining == 0 ? "checkmark" : guide.symbol)
                        .font(.system(size: 42, weight: .light)).foregroundStyle(guide.tint)
                }
                VStack(spacing: 9) {
                    Text(remaining == 0 ? "给自己一个小小的肯定" : guide.title)
                        .font(.system(size: 24, weight: .semibold, design: .rounded))
                    Text(remaining == 0 ? "这段休息结束了，感觉好一点了吗？" : guide.steps[step])
                        .font(.system(size: 14)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center).frame(height: 42).frame(maxWidth: 350)
                }
                Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                    .font(.system(size: 36, weight: .semibold, design: .rounded)).monospacedDigit()
                    .accessibilityLabel("休息剩余 \(remaining) 秒")
                ProgressView(value: min(1, elapsed / Double(guide.duration))).tint(guide.tint)
                    .frame(maxWidth: 280)
                if remaining == 0 {
                    Button {
                        guard !recorded else { return }
                        recorded = true
                        store.complete(guide.kind)
                        dismiss()
                    } label: {
                        Label("完成并记一次\(guide.kind == .eyes ? "眼睛休息" : "活动")", systemImage: "checkmark")
                    }
                    .buttonStyle(.borderedProminent).tint(guide.tint).controlSize(.large).disabled(recorded)
                } else {
                    Button("提前结束") { dismiss() }.buttonStyle(.bordered).controlSize(.large)
                }
                Text(guide == .shoulders ? "动作轻柔，以舒适为先；不适时请停止。" : "按自己的节奏来，随时可以结束。")
                    .font(.caption).foregroundStyle(.tertiary)
            }
            .padding(26).frame(width: 430)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .preferredColorScheme(store.appearance.colorScheme)
    }
}
