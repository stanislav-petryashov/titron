// Usage: swift scripts/icon.swift. Draws the app icon and writes Packages/Titron/Resources/Titron.icns.
// The subtitle window in small: a short blue line (English) over a long white one (Russian).
import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: alpha)
}

/// On a 1024 grid with the origin at the top left, as in the sketch.
func draw(_ context: CGContext, pixels: Int) {
    let space = CGColorSpace(name: CGColorSpace.sRGB)!
    func pill(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat, _ radius: CGFloat) -> CGPath {
        CGPath(roundedRect: CGRect(x: x, y: y, width: width, height: height), cornerWidth: radius, cornerHeight: radius, transform: nil)
    }
    func fill(_ path: CGPath, _ colors: [CGColor], _ stops: [CGFloat], from: CGPoint, to: CGPoint) {
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.drawLinearGradient(CGGradient(colorsSpace: space, colors: colors as CFArray, locations: stops)!, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        context.restoreGState()
    }
    func shadowed(_ path: CGPath, offset: CGFloat, blur: CGFloat, alpha: CGFloat) {
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -offset * CGFloat(pixels) / 1024), blur: blur * CGFloat(pixels) / 1024, color: color(0x05080C, alpha))
        context.addPath(path)
        context.setFillColor(color(0x121820))
        context.fillPath()
        context.restoreGState()
    }
    context.translateBy(x: 0, y: CGFloat(pixels))
    context.scaleBy(x: CGFloat(pixels) / 1024, y: -CGFloat(pixels) / 1024)

    let plate = pill(100, 100, 824, 824, 190)
    shadowed(plate, offset: 14, blur: 32, alpha: 0.32)
    fill(plate, [color(0x243040), color(0x0D1218)], [0, 1], from: CGPoint(x: 0, y: 100), to: CGPoint(x: 0, y: 924))
    context.saveGState()
    context.addPath(plate)
    context.clip()
    context.drawRadialGradient(CGGradient(colorsSpace: space, colors: [color(0x9CCEF2, 0.2), color(0x9CCEF2, 0)] as CFArray, locations: [0, 1])!,
                               startCenter: CGPoint(x: 330, y: 200), startRadius: 0, endCenter: CGPoint(x: 330, y: 200), endRadius: 700, options: [])
    context.restoreGState()
    fill(pill(103, 103, 818, 818, 187).copy(strokingWithWidth: 6, lineCap: .butt, lineJoin: .miter, miterLimit: 10),
         [color(0xFFFFFF, 0.32), color(0xFFFFFF, 0.03), color(0xFFFFFF, 0.09)], [0, 0.45, 1], from: CGPoint(x: 0, y: 100), to: CGPoint(x: 0, y: 924))

    // Below 64 px the lines are thicker, or the blue one turns into a hair.
    let small = pixels < 64
    let english = small ? pill(230, 300, 340, 140, 70) : pill(250, 340, 310, 92, 46), russian = small ? pill(230, 520, 564, 200, 100) : pill(250, 532, 524, 150, 75)
    if !small { shadowed(english, offset: 10, blur: 24, alpha: 0.4); shadowed(russian, offset: 10, blur: 24, alpha: 0.4) }
    fill(english, [color(0xB4DBF7), color(0x8EC4EC)], [0, 1], from: CGPoint(x: 0, y: english.boundingBox.minY), to: CGPoint(x: 0, y: english.boundingBox.maxY))
    fill(russian, [color(0xFFFFFF), color(0xFFFFFF), color(0xB4BECB)], [0, 0.7, 1], from: CGPoint(x: russian.boundingBox.minX, y: 0), to: CGPoint(x: russian.boundingBox.maxX, y: 0))
}

let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let set = FileManager.default.temporaryDirectory.appending(path: "Titron.iconset"), output = root.appending(path: "Packages/Titron/Resources/Titron.icns")
try? FileManager.default.removeItem(at: set)
try FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for (points, scale) in [16, 32, 128, 256, 512].flatMap({ size in [(size, 1), (size, 2)] }) {
    let pixels = points * scale
    let context = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(context, pixels: pixels)
    let png = NSBitmapImageRep(cgImage: context.makeImage()!).representation(using: .png, properties: [:])!
    try png.write(to: set.appending(path: "icon_\(points)x\(points)\(scale == 2 ? "@2x" : "").png"))
}
let tool = Process()
tool.executableURL = URL(filePath: "/usr/bin/iconutil")
tool.arguments = ["-c", "icns", "-o", output.path, set.path]
try tool.run()
tool.waitUntilExit()
try? FileManager.default.removeItem(at: set)
exit(tool.terminationStatus)
