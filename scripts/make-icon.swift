// Generates the macOS app icon (a green gradient rounded tile with a white
// figure.walk glyph) and writes all required sizes into the AppIcon.appiconset.
// Run: swift scripts/make-icon.swift
import AppKit
import Foundation

let appiconset = "WalkingPadTracker/Assets.xcassets/AppIcon.appiconset"
try? FileManager.default.createDirectory(
    atPath: appiconset, withIntermediateDirectories: true)

func rep(_ dim: Int) -> NSBitmapImageRep {
    NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: dim, pixelsHigh: dim, bitsPerSample: 8,
        samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
        bytesPerRow: 0, bitsPerPixel: 0)!
}

func draw(into rep: NSBitmapImageRep, dim: Int) {
    NSGraphicsContext.saveGraphicsState()
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    ctx.imageInterpolation = .high
    NSGraphicsContext.current = ctx
    let size = CGFloat(dim)
    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    let inset = size * 0.06
    let tile = NSBezierPath(
        roundedRect: rect.insetBy(dx: inset, dy: inset),
        xRadius: size * 0.2, yRadius: size * 0.2)
    let gradient = NSGradient(
        starting: NSColor(srgbRed: 0.18, green: 0.78, blue: 0.44, alpha: 1),
        ending: NSColor(srgbRed: 0.05, green: 0.52, blue: 0.50, alpha: 1))!
    gradient.draw(in: tile, angle: -90)
    let config = NSImage.SymbolConfiguration(pointSize: size * 0.46, weight: .semibold)
        .applying(NSImage.SymbolConfiguration(paletteColors: [.white]))
    if let glyph = NSImage(systemSymbolName: "figure.walk", accessibilityDescription: nil)?
        .withSymbolConfiguration(config)
    {
        let s = glyph.size
        glyph.draw(
            at: NSPoint(x: (size - s.width) / 2, y: (size - s.height) / 2),
            from: .zero, operation: .sourceOver, fraction: 1)
    }
    NSGraphicsContext.restoreGraphicsState()
}

let sizes = [16, 32, 64, 128, 256, 512, 1024]
for dim in sizes {
    let bitmap = rep(dim)
    draw(into: bitmap, dim: dim)
    let png = bitmap.representation(using: .png, properties: [:])!
    try! png.write(to: URL(fileURLWithPath: "\(appiconset)/icon_\(dim).png"))
}

let contents = """
{
  "images" : [
    { "idiom" : "mac", "scale" : "1x", "size" : "16x16", "filename" : "icon_16.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "16x16", "filename" : "icon_32.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "32x32", "filename" : "icon_32.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "32x32", "filename" : "icon_64.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "128x128", "filename" : "icon_128.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "128x128", "filename" : "icon_256.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "256x256", "filename" : "icon_256.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "256x256", "filename" : "icon_512.png" },
    { "idiom" : "mac", "scale" : "1x", "size" : "512x512", "filename" : "icon_512.png" },
    { "idiom" : "mac", "scale" : "2x", "size" : "512x512", "filename" : "icon_1024.png" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""
try! contents.write(toFile: "\(appiconset)/Contents.json", atomically: true, encoding: .utf8)
print("Wrote app icon to \(appiconset)")
