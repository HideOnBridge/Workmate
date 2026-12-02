import AppKit
import SwiftUI

/// Today's top priorities (3-item focus list) integrated into Today and Focus workspaces.
struct DailyPrioritiesCard: View {
    @EnvironmentObject private var store: WorkmateStore
    @State private var draftTitle = ""
    var compact = false

    private var todayTasks: [DailyTask] {
        store.workspaceData.todayTasks(on: store.now, calendar: store.schedule.calendar)
    }
    private var previousUnfinished: [DailyTask] {
        store.workspaceData.unfinishedPreviousTasks(before: store.now, calendar: store.schedule.calendar)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("今日大事", systemImage: "checklist").font(.system(size: 16, weight: .semibold))
                Text("推荐聚焦最重要的 3 件事").font(.caption).foregroundStyle(.secondary)
                Spacer()
                if !previousUnfinished.isEmpty {
                    Button("带入昨日未完成 (\(previousUnfinished.count))") {
                        store.carryOverUnfinishedTasks()
                    }.buttonStyle(.link).font(.caption)
                }
            }

            if todayTasks.isEmpty {
                Text("写下今天最想推进的一两件事，开始专注时会自动记录每件事消耗的时间。")
                    .font(.caption).foregroundStyle(.secondary)
            } else {
                VStack(spacing: 8) {
                    ForEach(todayTasks) { task in
                        let isSelected = store.workspaceData.activeTaskID == task.id && !task.isCompleted
                        HStack(spacing: 10) {
                            Button {
                                store.toggleDailyTask(task.id)
                            } label: {
                                Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 16))
                                    .foregroundStyle(task.isCompleted ? Color.teal : Color.secondary)
                            }.buttonStyle(.plain).accessibilityLabel(task.isCompleted ? "标记未完成" : "标记完成")

                            VStack(alignment: .leading, spacing: 2) {
                                Text(task.title)
                                    .font(.system(size: 13.5, weight: isSelected ? .semibold : .regular))
                                    .strikethrough(task.isCompleted)
                                    .foregroundStyle(task.isCompleted ? .secondary : .primary)
                                if task.focusMinutes > 0 {
                                    Text("已专注 \(task.focusMinutes) 分钟 · \(task.pomodoros) 段")
                                        .font(.caption2).foregroundStyle(.teal)
                                }
                            }
                            Spacer()
                            if !task.isCompleted {
                                Button {
                                    store.selectActiveTask(isSelected ? nil : task.id)
                                } label: {
                                    Text(isSelected ? "当前专注" : "设为专注")
                                        .font(.caption2.weight(.medium))
                                }
                                .buttonStyle(.bordered)
                                .tint(isSelected ? .teal : .secondary)
                                .controlSize(.small)
                            }
                            Button {
                                store.deleteDailyTask(task.id)
                            } label: {
                                Image(systemName: "trash").font(.caption).foregroundStyle(.secondary)
                            }.buttonStyle(.plain).help("删除")
                        }
                        .padding(.horizontal, 12).padding(.vertical, 9)
                        .background(isSelected ? Color.teal.opacity(0.09) : Color(nsColor: .windowBackgroundColor).opacity(0.6), in: RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(isSelected ? Color.teal.opacity(0.35) : .clear))
                    }
                }
            }

            if todayTasks.count < WorkspaceToolsData.maxTodayTasks {
                HStack(spacing: 8) {
                    TextField("添加今日要推进的一件事…", text: $draftTitle)
                        .textFieldStyle(.roundedBorder)
                        .onSubmit { submit() }
                    Button("添加") { submit() }
                        .buttonStyle(.borderedProminent).tint(.teal)
                        .disabled(draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .padding(compact ? 16 : 18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))
    }

    private func submit() {
        guard !draftTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        store.addDailyTask(draftTitle)
        draftTitle = ""
    }
}

/// Pure offline procedural ambient sound mixer (rain, ocean, fireplace, cafe, pink noise).
struct AmbientMixerCard: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Label("离线环境白噪音", systemImage: store.ambientPlaying ? "speaker.wave.2.fill" : "speaker.slash")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(store.ambientPlaying ? .teal : .primary)
                Spacer()
                Button {
                    store.toggleAmbientPlayback()
                } label: {
                    Label(store.ambientPlaying ? "停止播放" : "开始播放", systemImage: store.ambientPlaying ? "stop.fill" : "play.fill")
                }
                .buttonStyle(.borderedProminent)
                .tint(store.ambientPlaying ? .orange : .teal)
                .controlSize(.small)
            }

            HStack(spacing: 8) {
                Text("场景预设").font(.caption).foregroundStyle(.secondary)
                ForEach(AmbientPreset.all) { preset in
                    Button(preset.title) { store.applyAmbientPreset(preset) }
                        .buttonStyle(.bordered).controlSize(.small)
                }
            }

            VStack(spacing: 10) {
                ForEach(AmbientChannel.allCases) { channel in
                    let val = store.ambientState.level(for: channel)
                    HStack(spacing: 12) {
                        Image(systemName: channel.symbol)
                            .frame(width: 18)
                            .foregroundStyle(val > 0.01 ? Color.teal : Color.secondary)
                        Text(channel.title).font(.caption).frame(width: 64, alignment: .leading)
                        Slider(
                            value: Binding(
                                get: { store.ambientState.level(for: channel) },
                                set: { store.setAmbientLevel($0, for: channel) }
                            ),
                            in: 0...1
                        ).tint(.teal)
                        Text("\(Int(val * 100))%").font(.caption2).monospacedDigit().foregroundStyle(.secondary).frame(width: 34, alignment: .trailing)
                    }
                }
            }

            Divider()

            HStack(spacing: 16) {
                HStack(spacing: 8) {
                    Text("总音量").font(.caption).foregroundStyle(.secondary)
                    Slider(
                        value: Binding(
                            get: { store.ambientState.masterVolume },
                            set: { store.setAmbientMasterVolume($0) }
                        ),
                        in: 0...1
                    ).frame(width: 120).tint(.teal)
                }
                Spacer()
                Toggle("专注开始自动播放", isOn: Binding(
                    get: { store.ambientState.autoPlayWithFocus },
                    set: { store.setAmbientAutoPlay($0) }
                )).toggleStyle(.switch).font(.caption)
            }
        }
        .padding(20)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 16))
    }
}

/// Full scratchpad + quick notes view in main window.
struct QuickNotesWorkspaceView: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("开会随手记电话、待办与灵感，自动保存在本机，也可直接从顶部菜单栏速记。")
                .font(.subheadline).foregroundStyle(.secondary)

            VStack(alignment: .leading, spacing: 10) {
                Text("随手草稿箱").font(.headline)
                TextEditor(text: Binding(
                    get: { store.workspaceData.scratchpadDraft },
                    set: { store.updateScratchpadDraft($0) }
                ))
                .font(.system(size: 13.5))
                .frame(minHeight: 110, maxHeight: 160)
                .padding(8)
                .background(Color(nsColor: .textBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.primary.opacity(0.1)))

                HStack {
                    Button {
                        store.saveDraftNote()
                    } label: {
                        Label("存为便签", systemImage: "pin.fill")
                    }
                    .buttonStyle(.borderedProminent).tint(.teal)
                    .disabled(store.workspaceData.scratchpadDraft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Button("复制草稿") {
                        store.copyToPasteboard(store.workspaceData.scratchpadDraft)
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.workspaceData.scratchpadDraft.isEmpty)

                    Spacer()
                    if !store.workspaceData.scratchpadDraft.isEmpty {
                        Button("清空") { store.updateScratchpadDraft("") }.buttonStyle(.link).font(.caption)
                    }
                }
            }
            .padding(18)
            .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 14))

            HStack {
                Text("已存便签").font(.headline)
                Spacer()
                Text("\(store.workspaceData.notes.count) 条").font(.caption).foregroundStyle(.secondary)
            }

            if store.workspaceData.notes.isEmpty {
                ContentUnavailableView("还没有已存便签", systemImage: "note.text", description: Text("在上方草稿箱或菜单栏输入内容后，点击「存为便签」即可留存。"))
                    .frame(minHeight: 150)
            } else {
                VStack(spacing: 10) {
                    ForEach(store.workspaceData.notes) { note in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(note.text)
                                .font(.system(size: 13.5))
                                .textSelection(.enabled)
                                .frame(maxWidth: .infinity, alignment: .leading)
                            HStack(spacing: 12) {
                                Text(note.updatedAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.caption2).foregroundStyle(.secondary)
                                Spacer()
                                Button { store.copyToPasteboard(note.text) } label: {
                                    Label("复制", systemImage: "doc.on.doc").font(.caption)
                                }.buttonStyle(.borderless)
                                Button { store.togglePinNote(note.id) } label: {
                                    Image(systemName: note.pinned ? "pin.fill" : "pin")
                                        .foregroundStyle(note.pinned ? Color.orange : Color.secondary)
                                }.buttonStyle(.borderless).help(note.pinned ? "取消置顶" : "置顶")
                                Button { store.deleteNote(note.id) } label: {
                                    Image(systemName: "trash").foregroundStyle(.secondary)
                                }.buttonStyle(.borderless).help("删除")
                            }
                        }
                        .padding(14)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
                        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(note.pinned ? Color.orange.opacity(0.35) : .clear))
                    }
                }
            }
        }
    }
}

/// Warm end-of-day wrap-up ritual sheet.
struct EndOfDayWrapUpView: View {
    @EnvironmentObject private var store: WorkmateStore
    @Environment(\.dismiss) private var dismiss

    private var summary: DailyActivitySummary { store.todaySummary }
    private var todayTasks: [DailyTask] { store.workspaceData.todayTasks(on: store.now, calendar: store.schedule.calendar) }
    private var doneCount: Int { todayTasks.filter(\.isCompleted).count }

    var body: some View {
        VStack(spacing: 22) {
            HStack {
                Label("下班仪式 · 今日收尾", systemImage: "sunset.fill").font(.caption.weight(.semibold)).foregroundStyle(.orange)
                Spacer()
                Button { dismiss() } label: { Image(systemName: "xmark") }.buttonStyle(.plain).foregroundStyle(.secondary)
            }

            ZStack {
                Circle().fill(LinearGradient(colors: [.orange.opacity(0.22), .teal.opacity(0.16)], startPoint: .topLeading, endPoint: .bottomTrailing)).frame(width: 92, height: 92)
                Image(systemName: "sparkles").font(.system(size: 38)).foregroundStyle(.orange)
            }

            VStack(spacing: 8) {
                Text(store.persona.wrapUpHeadline).font(.system(size: 24, weight: .bold, design: .rounded))
                Text(store.persona.wrapUpSubtitle)
                    .font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                metricBox("今日专注", "\(summary.focusMinutes) 分钟", "timer", .teal)
                metricBox("喝水照顾", "\(summary.count(for: .water)) / \(store.settings.dailyWaterGoal) 杯", "drop.fill", .blue)
                metricBox("活动与护眼", "\(summary.count(for: .movement) + summary.count(for: .eyes)) 次", "figure.walk", .purple)
            }

            if !todayTasks.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("今日大事进展：已完成 \(doneCount) / \(todayTasks.count) 件")
                        .font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    ForEach(todayTasks) { task in
                        HStack(spacing: 8) {
                            Image(systemName: task.isCompleted ? "checkmark.circle.fill" : "circle")
                                .foregroundStyle(task.isCompleted ? Color.teal : Color.secondary)
                            Text(task.title).font(.caption).strikethrough(task.isCompleted)
                            Spacer()
                            if task.focusMinutes > 0 {
                                Text("\(task.focusMinutes)m").font(.caption2).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .padding(14).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }

            let topApps = store.appUsage.topApps(on: store.now, calendar: store.schedule.calendar, limit: 3)
            if !topApps.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("今日主要专注应用").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        ForEach(topApps) { app in
                            Text("\(app.appName) \(max(1, app.minutes))m")
                                .font(.caption2).padding(.horizontal, 9).padding(.vertical, 5)
                                .background(.teal.opacity(0.1), in: Capsule())
                        }
                    }
                }
                .padding(12).frame(maxWidth: .infinity, alignment: .leading)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
            }

            HStack(spacing: 12) {
                Button {
                    store.skipToday()
                    store.feedback = "今天辛苦了，今日剩余提醒已暂停，下班愉快！"
                    dismiss()
                } label: {
                    Label("收工！暂停今日剩余提醒", systemImage: "moon.stars.fill")
                }.buttonStyle(.borderedProminent).tint(.teal).controlSize(.large)

                Button("我还要再忙一会儿") { dismiss() }.buttonStyle(.bordered).controlSize(.large)
            }
        }
        .padding(28)
        .frame(width: 470)
        .background(Color(nsColor: .windowBackgroundColor))
        .preferredColorScheme(store.appearance.colorScheme)
    }

    private func metricBox(_ title: String, _ value: String, _ symbol: String, _ tint: Color) -> some View {
        VStack(spacing: 6) {
            Image(systemName: symbol).foregroundStyle(tint).font(.title3)
            Text(value).font(.system(size: 16, weight: .bold, design: .rounded)).monospacedDigit()
            Text(title).font(.caption2).foregroundStyle(.secondary)
        }
        .padding(12).frame(maxWidth: .infinity)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }
}

/// Smart Presence, 20s Eye Break Overlay, and End-of-Day Ritual settings card.
struct SmartPresenceSettingsCard: View {
    @EnvironmentObject private var store: WorkmateStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label("V3 智能感知与护眼屏", systemImage: "sparkles").font(.headline)

            Toggle("离开电脑自动重置提醒计时", isOn: $store.presenceSettings.idleResetEnabled)
            if store.presenceSettings.idleResetEnabled {
                HStack {
                    Text("判定已离开工位的空闲时长").font(.caption).foregroundStyle(.secondary)
                    Spacer()
                    Picker("空闲时长", selection: $store.presenceSettings.idleResetMinutes) {
                        ForEach([3, 5, 10, 15], id: \.self) { m in Text("\(m) 分钟").tag(m) }
                    }.labelsHidden().frame(width: 110)
                }
            }

            Divider()
            Toggle("全屏演示 / 视频播放时自动静默", isOn: $store.presenceSettings.autoQuietFullscreen)
            Toggle("语音或视频会议中（麦克风占用）自动静默", isOn: $store.presenceSettings.autoQuietMicrophone)
            Text("仅读取 macOS 系统状态标记，不录音、不截屏，也无需额外系统隐私授权。")
                .font(.caption).foregroundStyle(.secondary)

            Divider()
            Toggle("护眼提醒使用 20 秒柔光全屏遮罩", isOn: $store.presenceSettings.eyeBreakOverlayEnabled)
            HStack {
                Button("体验 20 秒护眼柔光屏") { store.previewEyeBreakOverlay() }.buttonStyle(.bordered)
                Text("可随时按 Esc 跳过或延后 2 分钟").font(.caption).foregroundStyle(.secondary)
            }

            Divider()
            Toggle("启用下班仪式总结卡片", isOn: $store.presenceSettings.endOfDayEnabled)
            HStack {
                Text("每日提醒收工时间")
                Spacer()
                DatePicker("下班时间", selection: endOfDayBinding, displayedComponents: .hourAndMinute)
                    .labelsHidden()
                    .disabled(!store.presenceSettings.endOfDayEnabled)
                Button("立即预览") { store.showsWrapUp = true }.buttonStyle(.bordered)
            }
        }
        .padding(18)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    private var endOfDayBinding: Binding<Date> {
        Binding(
            get: { Calendar.current.startOfDay(for: store.now).addingTimeInterval(TimeInterval(store.presenceSettings.endOfDayMinute * 60)) },
            set: { value in
                let parts = Calendar.current.dateComponents([.hour, .minute], from: value)
                store.presenceSettings.endOfDayMinute = (parts.hour ?? 18) * 60 + (parts.minute ?? 30)
            }
        )
    }
}
