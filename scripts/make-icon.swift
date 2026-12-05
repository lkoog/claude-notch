// Draws the app icon (a dark tile with the notch pill) and writes Resources/AppIcon.icns.
// Run: swift scripts/make-icon.swift   (only needed when the design changes)
import AppKit

func render(_ px: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let s = CGFloat(px) / 1024

    // Tile: macOS icon grid leaves ~100px margin at 1024.
    let tile = NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s)
    let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185 * s, yRadius: 185 * s)
    NSGradient(starting: NSColor(calibratedWhite: 0.20, alpha: 1),
               ending: NSColor(calibratedWhite: 0.09, alpha: 1))!.draw(in: tilePath, angle: -90)

    // "Screen edge" line and the pill hanging from it.
    NSColor(calibratedWhite: 1, alpha: 0.08).setFill()
    NSRect(x: tile.minX, y: tile.maxY - 250 * s, width: tile.width, height: 4 * s).fill()
    // Flat top (hangs from the edge at y=674), rounded bottom, like the real pill.
    let pill = NSRect(x: 232 * s, y: 510 * s, width: 560 * s, height: 164 * s)
    NSColor.black.setFill()
    NSBezierPath(roundedRect: pill, xRadius: 80 * s, yRadius: 80 * s).fill()
    NSRect(x: pill.minX, y: pill.midY, width: pill.width, height: pill.height / 2).fill()

    // Green status dot, count bars, usage bar.
    NSColor(calibratedRed: 0.20, green: 0.85, blue: 0.45, alpha: 1).setFill()
    NSBezierPath(ovalIn: NSRect(x: 300 * s, y: 568 * s, width: 64 * s, height: 64 * s)).fill()
    NSColor(calibratedWhite: 1, alpha: 0.25).setFill()
    NSBezierPath(roundedRect: NSRect(x: 520 * s, y: 588 * s, width: 210 * s, height: 24 * s), xRadius: 12 * s, yRadius: 12 * s).fill()
    NSColor.white.setFill()
    NSBezierPath(roundedRect: NSRect(x: 520 * s, y: 588 * s, width: 130 * s, height: 24 * s), xRadius: 12 * s, yRadius: 12 * s).fill()
    NSColor(calibratedWhite: 1, alpha: 0.9).setFill()
    NSBezierPath(roundedRect: NSRect(x: 395 * s, y: 584 * s, width: 90 * s, height: 32 * s), xRadius: 16 * s, yRadius: 16 * s).fill()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

let fm = FileManager.default
let iconset = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("AppIcon.iconset")
try? fm.removeItem(at: iconset)
try! fm.createDirectory(at: iconset, withIntermediateDirectories: true)
for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"
        try! render(size * scale).representation(using: .png, properties: [:])!
            .write(to: iconset.appendingPathComponent(name))
    }
}
try! render(1024).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "Resources/AppIcon.png"))
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", iconset.path, "-o", "Resources/AppIcon.icns"]
try! p.run(); p.waitUntilExit()
print(p.terminationStatus == 0 ? "Wrote Resources/AppIcon.icns" : "iconutil failed")
