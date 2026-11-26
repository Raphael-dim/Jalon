import AppKit
import CoreGraphics
import ImageIO
import UniformTypeIdentifiers

// Run from the project root: swift Design/AlternateIcons.swift
struct Artwork {
    let name: String
    let background: UInt32
    let line: UInt32
    let dot: UInt32

    func render() throws {
        let size = 1024
        let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        context.setFillColor(color(background))
        context.fill(CGRect(x: 0, y: 0, width: size, height: size))
        context.setLineWidth(70)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        context.setStrokeColor(color(line))
        context.addLines(between: [
            CGPoint(x: 256, y: 314), CGPoint(x: 426, y: 314),
            CGPoint(x: 426, y: 512), CGPoint(x: 590, y: 512),
            CGPoint(x: 590, y: 710), CGPoint(x: 757, y: 710)
        ])
        context.strokePath()
        context.setFillColor(color(dot))
        context.fillEllipse(in: CGRect(x: 715, y: 668, width: 84, height: 84))
        let folder = URL(fileURLWithPath: "Resources/Assets.xcassets/\(name).appiconset", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appending(path: "\(name).png")
        let png = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
        CGImageDestinationAddImage(png, context.makeImage()!, nil)
        guard CGImageDestinationFinalize(png) else { throw CocoaError(.fileWriteUnknown) }
        let metadata = """
        {"images":[{"filename":"\(name).png","idiom":"universal","platform":"ios","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
        """
        try metadata.write(to: folder.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
    }

    private func color(_ rgb: UInt32) -> CGColor {
        CGColor(red: CGFloat((rgb >> 16) & 255) / 255,
                green: CGFloat((rgb >> 8) & 255) / 255,
                blue: CGFloat(rgb & 255) / 255, alpha: 1)
    }
}

try Artwork(name: "AppIconPaper", background: 0xF3EFE4, line: 0x182240, dot: 0xAB502F).render()
try Artwork(name: "AppIconGraphite", background: 0x262831, line: 0xE2E2DA, dot: 0x989BDD).render()

for (name, filename) in [("AppIcon", "Jalon"), ("AppIconPaper", "AppIconPaper"), ("AppIconGraphite", "AppIconGraphite")] {
    let catalog = URL(fileURLWithPath: "Resources/Assets.xcassets", isDirectory: true)
    let source = catalog.appending(path: "\(name).appiconset/\(filename).png")
    let preview = catalog.appending(path: "Preview\(name).imageset", directoryHint: .isDirectory)
    try FileManager.default.createDirectory(at: preview, withIntermediateDirectories: true)
    let options = [
        kCGImageSourceCreateThumbnailFromImageAlways: true,
        kCGImageSourceThumbnailMaxPixelSize: 360
    ] as CFDictionary
    guard let input = CGImageSourceCreateWithURL(source as CFURL, nil),
          let image = CGImageSourceCreateThumbnailAtIndex(input, 0, options),
          let png = CGImageDestinationCreateWithURL(preview.appending(path: "Preview.png") as CFURL,
                                                     UTType.png.identifier as CFString, 1, nil)
    else { throw CocoaError(.fileReadCorruptFile) }
    CGImageDestinationAddImage(png, image, nil)
    guard CGImageDestinationFinalize(png) else { throw CocoaError(.fileWriteUnknown) }
    let json = """
    {"images":[{"filename":"Preview.png","idiom":"universal"}],"info":{"author":"xcode","version":1}}
    """
    try json.write(to: preview.appending(path: "Contents.json"), atomically: true, encoding: .utf8)
}
