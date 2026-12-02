import AppKit
import Foundation
import SwiftUI

public enum StickyNoteColor: String, Codable, CaseIterable, Identifiable, Sendable {
    case amber
    case mint
    case sky
    case rose
    case graphite

    public var id: String { rawValue }
    public var title: String {
        switch self {
        case .amber: "暖杏"
        case .mint: "薄荷"
        case .sky: "晴空"
        case .rose: "浅樱"
        case .graphite: "石墨"
        }
    }

    var accentColor: Color {
        switch self {
        case .amber: Color(red: 0.92, green: 0.62, blue: 0.14)
        case .mint: Color(red: 0.16, green: 0.66, blue: 0.56)
        case .sky: Color(red: 0.22, green: 0.54, blue: 0.90)
        case .rose: Color(red: 0.86, green: 0.40, blue: 0.54)
        case .graphite: Color(red: 0.45, green: 0.47, blue: 0.52)
        }
    }

    var surfaceTint: Color {
        accentColor.opacity(0.16)
    }
}

public struct StickyPinItem: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public var title: String
    public var body: String
    public var color: StickyNoteColor
    public var opacity: Double
    public var collapsed: Bool
    public var isFloating: Bool
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        title: String,
        body: String,
        color: StickyNoteColor = .amber,
        opacity: Double = 0.96,
        collapsed: Bool = false,
        isFloating: Bool = true,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.body = body
        self.color = color
        self.opacity = min(max(opacity, 0.45), 1.0)
        self.collapsed = collapsed
        self.isFloating = isFloating
        self.updatedAt = updatedAt
    }
}

public struct StickyPinsStoreData: Codable, Equatable, Sendable {
    public var items: [StickyPinItem] = []
    public static let maxItems = 20

    public init(items: [StickyPinItem] = []) {
        self.items = items
    }

    @discardableResult
    public mutating func add(title: String, body: String, color: StickyNoteColor = .amber, now: Date = Date()) -> StickyPinItem? {
        let cleanBody = body.trimmingCharacters(in: .whitespacesAndNewlines)
        let cleanTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanBody.isEmpty || !cleanTitle.isEmpty else { return nil }
        let resolvedTitle = cleanTitle.isEmpty ? String(cleanBody.split(whereSeparator: \.isNewline).first ?? "桌面便利贴").prefix(26) : cleanTitle.prefix(26)
        let item = StickyPinItem(
            title: String(resolvedTitle),
            body: String(cleanBody.prefix(2000)),
            color: color,
            opacity: 0.96,
            collapsed: false,
            isFloating: true,
            updatedAt: now
        )
        items.insert(item, at: 0)
        if items.count > Self.maxItems {
            items = Array(items.prefix(Self.maxItems))
        }
        return item
    }

    public mutating func update(_ item: StickyPinItem, now: Date = Date()) {
        guard let idx = items.firstIndex(where: { $0.id == item.id }) else { return }
        var copy = item
        copy.opacity = min(max(item.opacity, 0.45), 1.0)
        copy.updatedAt = now
        items[idx] = copy
    }

    public mutating func setFloating(_ id: UUID, floating: Bool) {
        guard let idx = items.firstIndex(where: { $0.id == id }) else { return }
        items[idx].isFloating = floating
    }

    public mutating func delete(_ id: UUID) {
        items.removeAll { $0.id == id }
    }
}

/// Manages always-on-top desktop sticky notes and Snipaste-style pinned clipboard screenshots.
@MainActor
final class FloatingPinManager {
    private var stickyPanels: [UUID: NSPanel] = [:]
    private var imagePanels: [UUID: NSPanel] = [:]
    private var cascadeStep = 0

    var activeImagePinCount: Int { imagePanels.count }

    func syncTextStickies(
        _ items: [StickyPinItem],
        appearance: NSAppearance?,
        onUpdate: @escaping (StickyPinItem) -> Void,
        onHide: @escaping (UUID) -> Void
    ) {
        let floatingIDs = Set(items.filter(\.isFloating).map(\.id))
        for (id, panel) in stickyPanels where !floatingIDs.contains(id) {
            panel.orderOut(nil)
            stickyPanels.removeValue(forKey: id)
        }

        for item in items where item.isFloating {
            let panel: NSPanel
            if let existing = stickyPanels[item.id] {
                panel = existing
            } else {
                let created = makePanel(size: NSSize(width: 280, height: item.collapsed ? 44 : 210), activating: true)
                stickyPanels[item.id] = created
                panel = created
            }
            panel.appearance = appearance
            panel.alphaValue = item.opacity
            let targetHeight: CGFloat = item.collapsed ? 44 : max(panel.frame.height, 195)
            if abs(panel.frame.height - targetHeight) > 4 {
                let topY = panel.frame.maxY
                panel.setFrame(NSRect(x: panel.frame.minX, y: topY - targetHeight, width: panel.frame.width, height: targetHeight), display: true, animate: false)
            }
            panel.contentView = NSHostingView(rootView: FloatingStickyPanelView(
                item: item,
                onUpdate: onUpdate,
                onClose: { onHide(item.id) }
            ))
            panel.orderFront(nil)
        }
    }

    @discardableResult
    func pinClipboardImage(appearance: NSAppearance?) -> Bool {
        guard let image = Self.readPasteboardImage(), image.size.width > 0, image.size.height > 0 else {
            return false
        }
        pinImage(image, title: "桌面贴图", appearance: appearance)
        return true
    }

    func pinImage(_ image: NSImage, title: String, appearance: NSAppearance?) {
        let id = UUID()
        let maxW: CGFloat = 480
        let maxH: CGFloat = 360
        let scale = min(1.0, min(maxW / max(image.size.width, 1), maxH / max(image.size.height, 1)))
        let initialSize = NSSize(
            width: max(200, image.size.width * scale),
            height: max(140, image.size.height * scale + 34)
        )
        let panel = makePanel(size: initialSize, activating: false)
        panel.appearance = appearance
        imagePanels[id] = panel

        panel.contentView = NSHostingView(rootView: FloatingImagePinView(
            image: image,
            title: title,
            onSetOpacity: { [weak panel] alpha in panel?.alphaValue = alpha },
            onScale: { [weak panel] factor in
                guard let panel else { return }
                let newW = min(max(panel.frame.width * factor, 180), 960)
                let newH = min(max(panel.frame.height * factor, 130), 720)
                let center = NSPoint(x: panel.frame.midX, y: panel.frame.midY)
                panel.setFrame(NSRect(x: center.x - newW / 2, y: center.y - newH / 2, width: newW, height: newH), display: true, animate: true)
            },
            onClose: { [weak self] in
                self?.closeImagePin(id)
            }
        ))
        panel.orderFrontRegardless()
    }

    func closeImagePin(_ id: UUID) {
        imagePanels[id]?.orderOut(nil)
        imagePanels.removeValue(forKey: id)
    }

    func closeAllImagePins() {
        for panel in imagePanels.values { panel.orderOut(nil) }
        imagePanels.removeAll()
    }

    func closeAll() {
        for panel in stickyPanels.values { panel.orderOut(nil) }
        stickyPanels.removeAll()
        closeAllImagePins()
    }

    private func makePanel(size: NSSize, activating: Bool) -> NSPanel {
        let screen = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let offset = CGFloat((cascadeStep % 6) * 28)
        cascadeStep += 1
        let origin = NSPoint(
            x: max(screen.minX + 24, screen.maxX - size.width - 36 - offset),
            y: max(screen.minY + 40, screen.maxY - size.height - 64 - offset)
        )
        let mask: NSWindow.StyleMask = activating ? [.borderless, .resizable] : [.borderless, .nonactivatingPanel, .resizable]
        let panel = NSPanel(contentRect: NSRect(origin: origin, size: size), styleMask: mask, backing: .buffered, defer: false)
        panel.level = .floating
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.minSize = NSSize(width: 220, height: 44)
        return panel
    }

    private static func readPasteboardImage() -> NSImage? {
        let pb = NSPasteboard.general
        if let images = pb.readObjects(forClasses: [NSImage.self], options: nil) as? [NSImage], let first = images.first {
            return first
        }
        if let png = pb.data(forType: .png), let img = NSImage(data: png) { return img }
        if let tiff = pb.data(forType: .tiff), let img = NSImage(data: tiff) { return img }
        return nil
    }
}

private struct FloatingStickyPanelView: View {
    @State private var draftTitle: String
    @State private var draftBody: String
    @State private var color: StickyNoteColor
    @State private var opacity: Double
    @State private var collapsed: Bool
    private let itemID: UUID
    let onUpdate: (StickyPinItem) -> Void
    let onClose: () -> Void

    init(item: StickyPinItem, onUpdate: @escaping (StickyPinItem) -> Void, onClose: @escaping () -> Void) {
        self.itemID = item.id
        _draftTitle = State(initialValue: item.title)
        _draftBody = State(initialValue: item.body)
        _color = State(initialValue: item.color)
        _opacity = State(initialValue: item.opacity)
        _collapsed = State(initialValue: item.collapsed)
        self.onUpdate = onUpdate
        self.onClose = onClose
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Circle().fill(color.accentColor).frame(width: 9, height: 9)
                TextField("便签标题", text: $draftTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, weight: .semibold))
                    .onChange(of: draftTitle) { _, _ in pushUpdate() }
                Spacer(minLength: 4)
                Menu {
                    ForEach(StickyNoteColor.allCases) { c in
                        Button(c.title) { color = c; pushUpdate() }
                    }
                    Divider()
                    Button("不透明 (100%)") { opacity = 0.98; pushUpdate() }
                    Button("微透明 (80%)") { opacity = 0.80; pushUpdate() }
                    Button("半透明 (60%)") { opacity = 0.60; pushUpdate() }
                } label: {
                    Image(systemName: "paintpalette").font(.caption)
                }.menuStyle(.borderlessButton).frame(width: 20)

                Button {
                    collapsed.toggle()
                    pushUpdate()
                } label: {
                    Image(systemName: collapsed ? "chevron.down" : "chevron.up").font(.caption2)
                }.buttonStyle(.plain).help(collapsed ? "展开" : "折叠")

                Button(action: onClose) {
                    Image(systemName: "xmark").font(.caption2)
                }.buttonStyle(.plain).help("收起悬浮贴纸")
            }
            .padding(.horizontal, 12).padding(.vertical, 9)
            .background(color.surfaceTint)

            if !collapsed {
                Divider()
                TextEditor(text: $draftBody)
                    .font(.system(size: 13))
                    .scrollContentBackground(.hidden)
                    .padding(10)
                    .onChange(of: draftBody) { _, _ in pushUpdate() }
            }
        }
        .background(.regularMaterial)
        .background(color.surfaceTint.opacity(0.45))
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 13, style: .continuous).strokeBorder(color.accentColor.opacity(0.35), lineWidth: 1))
    }

    private func pushUpdate() {
        onUpdate(StickyPinItem(
            id: itemID,
            title: draftTitle,
            body: draftBody,
            color: color,
            opacity: opacity,
            collapsed: collapsed,
            isFloating: true
        ))
    }
}

private struct FloatingImagePinView: View {
    let image: NSImage
    let title: String
    let onSetOpacity: (Double) -> Void
    let onScale: (CGFloat) -> Void
    let onClose: () -> Void

    @State private var opacityStep = 0
    private let opacities: [Double] = [1.0, 0.78, 0.55]

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                Image(systemName: "pin.fill").font(.caption2).foregroundStyle(.orange)
                Text(title).font(.caption.weight(.semibold)).lineLimit(1)
                Spacer()
                Button { onScale(0.85) } label: { Image(systemName: "minus.magnifyingglass").font(.caption2) }.buttonStyle(.plain).help("缩小")
                Button { onScale(1.18) } label: { Image(systemName: "plus.magnifyingglass").font(.caption2) }.buttonStyle(.plain).help("放大")
                Button {
                    opacityStep = (opacityStep + 1) % opacities.count
                    onSetOpacity(opacities[opacityStep])
                } label: {
                    Image(systemName: "circle.lefthalf.filled").font(.caption2)
                }.buttonStyle(.plain).help("切换透明度")
                Button(action: onClose) {
                    Image(systemName: "xmark.circle.fill").font(.caption).foregroundStyle(.secondary)
                }.buttonStyle(.plain).help("关闭贴图")
            }
            .padding(.horizontal, 10).padding(.vertical, 6)
            .background(.ultraThinMaterial)

            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color.black.opacity(0.06))
        }
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 12, style: .continuous).strokeBorder(Color.orange.opacity(0.45), lineWidth: 1.5))
    }
}
