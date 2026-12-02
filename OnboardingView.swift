import SwiftUI

struct WelcomeView: View {
    @EnvironmentObject private var store: WorkmateStore
    @Environment(\.dismiss) private var dismiss
    @State private var selectedProfile = "steady"

    var body: some View {
        VStack(alignment: .leading, spacing: 23) {
            HStack(spacing: 14) {
                Image(systemName: "heart.text.square.fill").font(.system(size: 38)).foregroundStyle(.teal)
                VStack(alignment: .leading, spacing: 4) {
                    Text("你好，我是 Workmate").font(.system(size: 23, weight: .semibold, design: .rounded))
                    Text("让工作有节奏，也给自己留些空间。")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }

            HStack(spacing: 12) {
                WelcomeFeature(symbol: "drop.fill", title: "喝水", tint: .blue)
                WelcomeFeature(symbol: "figure.walk", title: "活动", tint: .orange)
                WelcomeFeature(symbol: "eye.fill", title: "护眼", tint: .purple)
                WelcomeFeature(symbol: "timer", title: "专注", tint: .teal)
            }

            VStack(alignment: .leading, spacing: 11) {
                Text("选择适合自己的节奏").font(.system(size: 15, weight: .semibold))
                WelcomeProfile(title: "均衡", detail: "喝水 60 分钟 · 活动 60 分钟 · 护眼 30 分钟", id: "steady", selection: $selectedProfile)
                WelcomeProfile(title: "温和", detail: "更少打扰，适合长时间会议或专注工作", id: "gentle", selection: $selectedProfile)
                WelcomeProfile(title: "保留当前", detail: "继续使用已保存的提醒偏好", id: "keep", selection: $selectedProfile)
            }

            HStack {
                Label("设置与统计保存在本机", systemImage: "lock.shield")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                if store.notificationStatus != "已允许" {
                    Button("开启系统通知") { store.requestNotifications() }.buttonStyle(.link)
                }
            }
            HStack {
                Button("稍后再选") {
                    store.finishWelcome(profile: "keep")
                    dismiss()
                }.buttonStyle(.bordered)
                Button("开始使用") {
                    store.finishWelcome(profile: selectedProfile)
                    dismiss()
                }.buttonStyle(.borderedProminent).tint(.teal)
            }
        }
        .padding(28).frame(width: 620)
        .background(Color(nsColor: .windowBackgroundColor))
    }
}

private struct WelcomeFeature: View {
    let symbol: String
    let title: String
    let tint: Color

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Image(systemName: symbol).font(.system(size: 21)).foregroundStyle(tint)
            Text(title).font(.caption.weight(.medium))
        }
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .leading)
        .padding(14).background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }
}

private struct WelcomeProfile: View {
    let title: String
    let detail: String
    let id: String
    @Binding var selection: String

    var body: some View {
        Button { selection = id } label: {
            HStack(spacing: 12) {
                Image(systemName: selection == id ? "largecircle.fill.circle" : "circle")
                    .foregroundStyle(selection == id ? Color.teal : Color.secondary)
                VStack(alignment: .leading, spacing: 3) {
                    Text(title).font(.subheadline.weight(.medium)).foregroundStyle(.primary)
                    Text(detail).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .padding(13).frame(maxWidth: .infinity, alignment: .leading)
            .background(selection == id ? Color.teal.opacity(0.07) : Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
        }
        .buttonStyle(.plain).accessibilityAddTraits(selection == id ? .isSelected : [])
    }
}
