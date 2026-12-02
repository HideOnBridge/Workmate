#!/usr/bin/env swift
import AppKit
import Foundation

// Run from any directory: xcrun swift scripts/generate-icon.swift [resource-directory]
// The icon is drawn at its final pixel sizes so the ICNS includes crisp Retina variants.
let scriptURL = URL(fileURLWithPath: #filePath).standardizedFileURL
let resources = CommandLine.arguments.count > 1
    ? URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
    : scriptURL.deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources")
let iconset = resources.appendingPathComponent("AppIcon.iconset", isDirectory: true)
let manager = FileManager.default
try manager.createDirectory(at: iconset, withIntermediateDirectories: true)

func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: r / 255, green: g / 255, blue: b / 255, alpha: alpha)
}

func png(size: Int) throws -> Data {
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true,
                                        isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let graphics = NSGraphicsContext(bitmapImageRep: bitmap) else {
        fatalError("Cannot allocate icon canvas")
    }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = graphics
    defer { NSGraphicsContext.restoreGraphicsState() }
    graphics.imageInterpolation = .high
    let context = graphics.cgContext
    context.scaleBy(x: CGFloat(size) / 1024, y: CGFloat(size) / 1024)

    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 184, yRadius: 184)
    NSGraphicsContext.saveGraphicsState()
    let shadow = NSShadow()
    shadow.shadowColor = color(0, 54, 66, 0.25)
    shadow.shadowBlurRadius = 28
    shadow.shadowOffset = NSSize(width: 0, height: -12)
    shadow.set()
    color(12, 160, 163).setFill()
    tile.fill()
    NSGraphicsContext.restoreGraphicsState()

    let gradient = NSGradient(colorsAndLocations:
        (color(43, 211, 218), 0), (color(9, 183, 187), 0.45), (color(7, 142, 143), 1))!
    gradient.draw(in: tile, angle: -65)

    // A gentle rim keeps the shape legible in both light and dark docks.
    NSGraphicsContext.saveGraphicsState()
    tile.addClip()
    let rim = NSBezierPath(roundedRect: NSRect(x: 101.5, y: 101.5, width: 821, height: 821), xRadius: 183, yRadius: 183)
    color(255, 255, 255, 0.26).setStroke()
    rim.lineWidth = 3
    rim.stroke()
    NSGraphicsContext.restoreGraphicsState()

    // The large leaf and droplet are intentionally simple enough to read at 16 px.
    let leaf = NSBezierPath()
    leaf.move(to: NSPoint(x: 327, y: 363))
    leaf.curve(to: NSPoint(x: 733, y: 707), controlPoint1: NSPoint(x: 298, y: 601), controlPoint2: NSPoint(x: 532, y: 723))
    leaf.curve(to: NSPoint(x: 327, y: 363), controlPoint1: NSPoint(x: 754, y: 461), controlPoint2: NSPoint(x: 547, y: 302))
    leaf.close()
    color(255, 255, 255).setFill()
    leaf.fill()

    let stem = NSBezierPath()
    stem.move(to: NSPoint(x: 286, y: 305))
    stem.curve(to: NSPoint(x: 388, y: 416), controlPoint1: NSPoint(x: 315, y: 350), controlPoint2: NSPoint(x: 350, y: 389))
    stem.lineWidth = 27
    stem.lineCapStyle = .round
    color(255, 255, 255).setStroke()
    stem.stroke()

    let vein = NSBezierPath()
    vein.move(to: NSPoint(x: 353, y: 383))
    vein.curve(to: NSPoint(x: 677, y: 650), controlPoint1: NSPoint(x: 451, y: 494), controlPoint2: NSPoint(x: 575, y: 579))
    vein.lineWidth = 23
    vein.lineCapStyle = .round
    color(9, 164, 166).setStroke()
    vein.stroke()

    let drop = NSBezierPath()
    drop.move(to: NSPoint(x: 331, y: 724))
    drop.curve(to: NSPoint(x: 279, y: 621), controlPoint1: NSPoint(x: 319, y: 695), controlPoint2: NSPoint(x: 279, y: 654))
    drop.curve(to: NSPoint(x: 383, y: 621), controlPoint1: NSPoint(x: 279, y: 549), controlPoint2: NSPoint(x: 383, y: 549))
    drop.curve(to: NSPoint(x: 331, y: 724), controlPoint1: NSPoint(x: 383, y: 654), controlPoint2: NSPoint(x: 343, y: 695))
    drop.close()
    color(255, 255, 255, 0.96).setFill()
    drop.fill()

    guard let result = bitmap.representation(using: .png, properties: [:]) else {
        fatalError("Cannot encode icon PNG")
    }
    return result
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let suffix = scale == 1 ? "" : "@2x"
        let destination = iconset.appendingPathComponent("icon_\(points)x\(points)\(suffix).png")
        try png(size: points * scale).write(to: destination)
    }
}
try png(size: 1024).write(to: resources.appendingPathComponent("AppIcon.png"))

let compiler = Process()
compiler.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
compiler.arguments = ["--convert", "icns", "--output", resources.appendingPathComponent("AppIcon.icns").path, iconset.path]
try compiler.run()
compiler.waitUntilExit()
guard compiler.terminationStatus == 0 else { fatalError("iconutil failed") }
print(resources.appendingPathComponent("AppIcon.icns").path)
