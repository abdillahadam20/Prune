// Draws packaging/Prune.icns from the logo. Run after changing design/logo/prune-icon.svg:
//   swift scripts/icon.swift
import AppKit

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Prune-\(getpid()).iconset")
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
defer { try? FileManager.default.removeItem(at: set) }

guard let logo = NSImage(contentsOfFile: "design/logo/prune-icon.svg") else { fatalError("Run this from the repo root") }
for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let image = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8,
                                     samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                                     bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: image)
        logo.draw(in: NSRect(x: 0, y: 0, width: pixels, height: pixels))
        let name = "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"
        try image.representation(using: .png, properties: [:])!.write(to: set.appendingPathComponent(name))
    }
}

let tool = try Process.run(URL(fileURLWithPath: "/usr/bin/iconutil"),
                           arguments: ["-c", "icns", set.path, "-o", "packaging/Prune.icns"])
tool.waitUntilExit()
guard tool.terminationStatus == 0 else { fatalError("iconutil failed") }
