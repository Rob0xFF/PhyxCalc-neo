#!/usr/bin/env swift
// Re-export the approved artwork without generative or content edits.
// Run from any directory: swift native/generate-icons.swift
import Foundation
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

let native = URL(fileURLWithPath: #filePath).standardizedFileURL.deletingLastPathComponent()
let artwork = native.appendingPathComponent("Resources/AppIcon")
let fm = FileManager.default
let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)!

func exportPNG(_ image: CGImage, _ size: Int, mac: Bool, to url: URL) throws {
    let alpha: CGImageAlphaInfo = mac ? .premultipliedLast : .noneSkipLast
    guard let context = CGContext(data: nil, width: size, height: size,
                                  bitsPerComponent: 8, bytesPerRow: size * 4,
                                  space: colorSpace, bitmapInfo: alpha.rawValue) else {
        fatalError("Cannot create icon context")
    }
    context.interpolationQuality = .high
    let full = CGRect(x: 0, y: 0, width: size, height: size)
    context.clear(full)
    if mac {
        // Legacy ICNS is not masked by an iOS asset catalog. Supply the macOS
        // rounded-square plate and transparent outer inset during export.
        // The selected artwork itself remains intact, scaled into that plate.
        let scale = CGFloat(size) / 1024
        let plate = full.insetBy(dx: 100 * scale, dy: 100 * scale)
        let mask = CGPath(roundedRect: plate, cornerWidth: 184 * scale,
                          cornerHeight: 184 * scale, transform: nil)
        context.addPath(mask)
        context.clip()
        context.draw(image, in: plate)
    } else {
        // iOS/iPadOS apply their own mask; keep the 1024px image opaque/square.
        context.draw(image, in: full)
    }
    guard let rendered = context.makeImage(),
          let destination = CGImageDestinationCreateWithURL(url as CFURL,
                                  UTType.png.identifier as CFString, 1, nil) else {
        fatalError("Cannot export \(url.path)")
    }
    CGImageDestinationAddImage(destination, rendered, nil)
    guard CGImageDestinationFinalize(destination) else {
        fatalError("Cannot finish \(url.path)")
    }
}

let temporary = fm.temporaryDirectory.appendingPathComponent("phyx-icons-" + UUID().uuidString)
defer { try? fm.removeItem(at: temporary) }
for appearance in ["", "-dark"] {
    let master = artwork.appendingPathComponent("PhyxCalcNeo\(appearance)-master.png")
    guard let source = CGImageSourceCreateWithURL(master as CFURL, nil),
          let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
          image.width == image.height else {
        fatalError("Missing or invalid square icon master: \(master.path)")
    }
    let iconset = temporary.appendingPathComponent("PhyxCalcNeo\(appearance).iconset")
    try fm.createDirectory(at: iconset, withIntermediateDirectories: true)
    for points in [16, 32, 128, 256, 512] {
        for scale in [1, 2] {
            let name = "icon_\(points)x\(points)" + (scale == 2 ? "@2x" : "") + ".png"
            try exportPNG(image, points * scale, mac: true, to: iconset.appendingPathComponent(name))
        }
    }
    let icns = artwork.appendingPathComponent("PhyxCalcNeo\(appearance).icns")
    let converter = Process()
    converter.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
    converter.arguments = ["-c", "icns", "-o", icns.path, iconset.path]
    try converter.run()
    converter.waitUntilExit()
    guard converter.terminationStatus == 0 else { fatalError("iconutil failed") }
    try exportPNG(image, 1024, mac: true, to: artwork.appendingPathComponent("PhyxCalcNeo\(appearance)-macOS-1024.png"))
    let ios = native.appendingPathComponent("iOS/Assets.xcassets/AppIcon.appiconset/AppIcon\(appearance)-1024.png")
    try exportPNG(image, 1024, mac: false, to: ios)
}
print("Exported light and dark macOS ICNS (16–1024px) and universal iPhone/iPad icons.")
