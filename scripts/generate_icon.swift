import AppKit

// 生成 ParticleFX 图标：深靛蓝圆角底 + 四角星群（与菜单栏 sparkles 图标一致）
// 用法: swift scripts/generate_icon.swift <输出目录>
// 输出: <输出目录>/AppIcon.iconset 下的各尺寸 PNG，随后用 iconutil 打包为 .icns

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

// 绘制四角闪光星（凹弧边，与 SF Symbol sparkles 造型一致）
func drawSparkle(center: CGPoint, radius: CGFloat, color: NSColor, innerRatio: CGFloat = 0.17) {
    color.setFill()
    let path = NSBezierPath()
    let inner = radius * innerRatio
    let tips = [
        CGPoint(x: center.x, y: center.y + radius),
        CGPoint(x: center.x + radius, y: center.y),
        CGPoint(x: center.x, y: center.y - radius),
        CGPoint(x: center.x - radius, y: center.y),
    ]
    path.move(to: tips[0])
    for i in 0..<4 {
        let nextTip = tips[(i + 1) % 4]
        // 内凹控制点沿十字方向靠近中心，形成修长尖角
        let c1: CGPoint
        let c2: CGPoint
        switch i {
        case 0:
            c1 = CGPoint(x: center.x, y: center.y + inner)
            c2 = CGPoint(x: center.x + inner, y: center.y)
        case 1:
            c1 = CGPoint(x: center.x + inner, y: center.y)
            c2 = CGPoint(x: center.x, y: center.y - inner)
        case 2:
            c1 = CGPoint(x: center.x, y: center.y - inner)
            c2 = CGPoint(x: center.x - inner, y: center.y)
        default:
            c1 = CGPoint(x: center.x - inner, y: center.y)
            c2 = CGPoint(x: center.x, y: center.y + inner)
        }
        path.curve(to: nextTip, controlPoint1: c1, controlPoint2: c2)
    }
    path.close()
    path.fill()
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
            NSColor(calibratedRed: 0.24, green: 0.28, blue: 0.58, alpha: 1.0),
            NSColor(calibratedRed: 0.09, green: 0.11, blue: 0.24, alpha: 1.0)
        ])!
        gradient.draw(in: bgPath, angle: -60)

        let starColor = NSColor(calibratedRed: 0.97, green: 0.97, blue: 1.0, alpha: 1.0)
        // 主星（左下偏中）+ 副星（右上）+ 点缀小星（左上），构图参照 sparkles
        drawSparkle(center: CGPoint(x: size * 0.47, y: size * 0.46), radius: size * 0.245, color: starColor)
        drawSparkle(center: CGPoint(x: size * 0.73, y: size * 0.72), radius: size * 0.115, color: starColor, innerRatio: 0.2)
        drawSparkle(center: CGPoint(x: size * 0.26, y: size * 0.75), radius: size * 0.055, color: starColor, innerRatio: 0.2)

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
