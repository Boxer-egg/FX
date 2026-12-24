import AppKit

// 生成 ParticleFX 图标：深靛蓝圆角底 + 六角雪花 + 樱花点缀
// 用法: swift scripts/generate_icon.swift <输出目录>
// 输出: <输出目录>/icon.iconset 下的各尺寸 PNG，随后用 iconutil 打包为 .icns

let args = CommandLine.arguments
guard args.count >= 2 else {
    print("用法: swift scripts/generate_icon.swift <输出目录>")
    exit(1)
}
let outDir = args[1]
let iconsetPath = "\(outDir)/AppIcon.iconset"

try? FileManager.default.removeItem(atPath: iconsetPath)
do {
    try FileManager.default.createDirectory(atPath: iconsetPath, withIntermediateDirectories: true)
} catch {
    print("错误: 无法创建目录 \(iconsetPath)")
    exit(1)
}

func drawSnowflake(in center: CGPoint, radius: CGFloat, lineWidth: CGFloat) {
    NSColor(calibratedRed: 0.96, green: 0.98, blue: 1.0, alpha: 1.0).setStroke()
    let path = NSBezierPath()
    path.lineWidth = lineWidth
    path.lineCapStyle = .round

    for i in 0..<6 {
        let angle = CGFloat(i) * .pi / 3
        let dx = cos(angle), dy = sin(angle)
        path.move(to: CGPoint(x: center.x + dx * radius * 0.12, y: center.y + dy * radius * 0.12))
        path.line(to: CGPoint(x: center.x + dx * radius, y: center.y + dy * radius))

        let branchStart = CGPoint(x: center.x + dx * radius * 0.58, y: center.y + dy * radius * 0.58)
        let sideOffset: CGFloat = .pi / 4
        let sideLength = radius * 0.28
        for sign in [-1.0, 1.0] as [CGFloat] {
            let a = angle + sign * sideOffset
            path.move(to: branchStart)
            path.line(to: CGPoint(x: branchStart.x + cos(a) * sideLength,
                                  y: branchStart.y + sin(a) * sideLength))
        }
    }
    path.stroke()
}

func drawPetal(center: CGPoint, length: CGFloat, width: CGFloat, angle: CGFloat, color: NSColor) {
    NSGraphicsContext.current?.saveGraphicsState()
    color.setFill()
    let transform = NSAffineTransform()
    transform.translateX(by: center.x, yBy: center.y)
    transform.rotate(byRadians: angle)
    transform.concat()
    NSBezierPath(ovalIn: NSRect(x: -width / 2, y: -length / 2, width: width, height: length)).fill()
    NSGraphicsContext.current?.restoreGraphicsState()
}

func render(size: CGFloat) -> Data? {
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { _ in
        // macOS Big Sur+ 图标网格：1024 画布内嵌 824x824 圆角底板
        let inset = size * (100.0 / 1024.0)
        let bgRect = NSRect(x: inset, y: inset, width: size - 2 * inset, height: size - 2 * inset)
        let corner = size * 0.18
        let bgPath = NSBezierPath(roundedRect: bgRect, xRadius: corner, yRadius: corner)

        NSGraphicsContext.current?.saveGraphicsState()
        bgPath.addClip()
        let gradient = NSGradient(colors: [
            NSColor(calibratedRed: 0.22, green: 0.25, blue: 0.52, alpha: 1.0),
            NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.24, alpha: 1.0)
        ])!
        gradient.draw(in: bgPath, angle: -60)

        // 大雪花主体
        drawSnowflake(in: CGPoint(x: size * 0.48, y: size * 0.52),
                      radius: size * 0.255, lineWidth: size * 0.026)
        // 小雪花点缀（右上）
        drawSnowflake(in: CGPoint(x: size * 0.74, y: size * 0.73),
                      radius: size * 0.06, lineWidth: size * 0.012)
        // 粉色樱花点缀（左下）
        NSColor(calibratedRed: 1.0, green: 0.66, blue: 0.78, alpha: 0.95).setFill()
        drawPetal(center: CGPoint(x: size * 0.26, y: size * 0.26),
                  length: size * 0.07, width: size * 0.042, angle: 0.5,
                  color: NSColor(calibratedRed: 1.0, green: 0.66, blue: 0.78, alpha: 0.95))
        drawPetal(center: CGPoint(x: size * 0.31, y: size * 0.22),
                  length: size * 0.06, width: size * 0.036, angle: -0.4,
                  color: NSColor(calibratedRed: 1.0, green: 0.72, blue: 0.82, alpha: 0.9))
        NSGraphicsContext.current?.restoreGraphicsState()
        return true
    }
    guard let tiff = image.tiffRepresentation,
          let rep = NSBitmapImageRep(data: tiff) else { return nil }
    return rep.representation(using: .png, properties: [:])
}

let specs: [(String, Int)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024),
]

for (name, px) in specs {
    guard let data = render(size: CGFloat(px)) else {
        print("错误: 渲染失败 \(name)")
        exit(1)
    }
    do {
        try data.write(to: URL(fileURLWithPath: "\(iconsetPath)/\(name)"))
    } catch {
        print("错误: 写入失败 \(name) \(error.localizedDescription)")
        exit(1)
    }
}
print("iconset 已生成: \(iconsetPath)")
