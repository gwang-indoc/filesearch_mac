// 生成应用图标：蓝色渐变圆角矩形 + 白色文件夹 + 放大镜徽章
// 用法: swift scripts/make_icon.swift <输出 iconset 目录>
import AppKit

let outputDir = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "AppIcon.iconset"
try FileManager.default.createDirectory(atPath: outputDir, withIntermediateDirectories: true)

func symbolImage(_ name: String, pointSize: CGFloat, color: NSColor) -> NSImage? {
    guard let base = NSImage(systemSymbolName: name, accessibilityDescription: nil) else { return nil }
    let config = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .medium)
        .applying(.init(paletteColors: [color]))
    return base.withSymbolConfiguration(config)
}

func draw(_ image: NSImage, centeredAt center: NSPoint, height: CGFloat) {
    let aspect = image.size.height > 0 ? image.size.width / image.size.height : 1
    let rect = NSRect(
        x: center.x - height * aspect / 2,
        y: center.y - height / 2,
        width: height * aspect,
        height: height
    )
    image.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1)
}

func renderIcon(pixels: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    defer { NSGraphicsContext.restoreGraphicsState() }

    let s = CGFloat(pixels)

    // macOS 风格：留边距的圆角矩形背景
    let margin = s * 0.098
    let bgRect = NSRect(x: margin, y: margin, width: s - margin * 2, height: s - margin * 2)
    let bg = NSBezierPath(roundedRect: bgRect, xRadius: bgRect.width * 0.225, yRadius: bgRect.width * 0.225)
    NSGradient(
        starting: NSColor(calibratedRed: 0.25, green: 0.58, blue: 0.98, alpha: 1),
        ending: NSColor(calibratedRed: 0.04, green: 0.30, blue: 0.82, alpha: 1)
    )!.draw(in: bg, angle: -90)

    // 白色文件夹
    if let folder = symbolImage("folder.fill", pointSize: s * 0.5, color: .white) {
        draw(folder, centeredAt: NSPoint(x: s * 0.5, y: s * 0.53), height: s * 0.42)
    }

    // 右下角放大镜徽章
    let badgeCenter = NSPoint(x: s * 0.635, y: s * 0.36)
    let badgeRadius = s * 0.155
    let badgeRect = NSRect(
        x: badgeCenter.x - badgeRadius, y: badgeCenter.y - badgeRadius,
        width: badgeRadius * 2, height: badgeRadius * 2
    )
    NSColor(calibratedRed: 0.03, green: 0.18, blue: 0.50, alpha: 1).setFill()
    NSBezierPath(ovalIn: badgeRect).fill()
    NSColor.white.setStroke()
    let ring = NSBezierPath(ovalIn: badgeRect.insetBy(dx: s * 0.012, dy: s * 0.012))
    ring.lineWidth = max(1, s * 0.018)
    ring.stroke()
    if let glass = symbolImage("magnifyingglass", pointSize: s * 0.2, color: .white) {
        draw(glass, centeredAt: badgeCenter, height: badgeRadius * 1.1)
    }

    return rep
}

// iconset 需要的全部规格：(基准点数, 缩放倍数)
let specs: [(Int, Int)] = [
    (16, 1), (16, 2), (32, 1), (32, 2),
    (128, 1), (128, 2), (256, 1), (256, 2),
    (512, 1), (512, 2),
]

for (base, scale) in specs {
    let rep = renderIcon(pixels: base * scale)
    let suffix = scale == 1 ? "" : "@\(scale)x"
    let path = "\(outputDir)/icon_\(base)x\(base)\(suffix).png"
    guard let data = rep.representation(using: .png, properties: [:]) else {
        fatalError("PNG 编码失败: \(path)")
    }
    try data.write(to: URL(fileURLWithPath: path))
}

print("iconset 已生成: \(outputDir)")
