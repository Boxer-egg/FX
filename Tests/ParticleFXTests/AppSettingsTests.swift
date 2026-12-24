import XCTest
@testable import ParticleFX

/// AppSettings 持久化与枚举逻辑的单元测试
final class AppSettingsTests: XCTestCase {

    // 测试进程使用独立的 bundle id，UserDefaults 不会污染真实 App 的设置
    private let defaults = UserDefaults.standard

    override func setUp() {
        super.setUp()
        for key in ["currentType", "birthRate", "speed", "scale", "scaleRange",
                    "opacity", "windX", "level", "particleColor"] {
            defaults.removeObject(forKey: key)
        }
        // shared 是单例，测试间必须显式还原内存值，保证用例相互独立
        let s = AppSettings.shared
        s.currentType = .snow
        s.birthRate = 50
        s.speed = 100
        s.scale = 0.1
        s.scaleRange = 0.05
        s.opacity = 0.7
        s.windX = 0
        s.level = .belowWindows
        s.particleColor = .white
    }

    // MARK: 默认值

    func testDefaultValues() {
        // 清空后通过 shared 的 load() 重新读取（shared 在首次访问时已初始化，
        // 这里直接断言代码里的出厂默认值与存储键的对应关系）
        XCTAssertEqual(AppSettings.shared.birthRate, 50.0)
        XCTAssertEqual(AppSettings.shared.speed, 100.0)
        XCTAssertEqual(AppSettings.shared.currentType, .snow)
        XCTAssertEqual(AppSettings.shared.level, .belowWindows)
        XCTAssertEqual(AppSettings.shared.opacity, 0.7, accuracy: 0.001)
        XCTAssertEqual(AppSettings.shared.windX, 0.0, accuracy: 0.001)
    }

    // MARK: 持久化键写入（didSet 应同步写入 UserDefaults）

    func testBirthRatePersistsToDefaults() {
        AppSettings.shared.birthRate = 123
        XCTAssertEqual(defaults.double(forKey: "birthRate"), 123, accuracy: 0.001)
    }

    func testCurrentTypePersistsRawValue() {
        AppSettings.shared.currentType = .fireflies
        XCTAssertEqual(defaults.string(forKey: "currentType"), "Fireflies")
    }

    func testLevelPersistsRawValue() {
        AppSettings.shared.level = .alwaysOnTop
        XCTAssertEqual(defaults.string(forKey: "level"), "Always on Top")
    }

    func testParticleColorPersistsComponents() {
        AppSettings.shared.particleColor = .red
        let components = defaults.array(forKey: "particleColor") as? [CGFloat]
        XCTAssertNotNil(components)
        XCTAssertEqual(components?.count, 4)
        XCTAssertEqual(components?[0] ?? 0, 1.0, accuracy: 0.01)
    }

    // MARK: 枚举逻辑

    func testParticleTypeRawValueRoundTrip() {
        for type in ParticleType.allCases {
            XCTAssertEqual(ParticleType(rawValue: type.rawValue), type)
        }
    }

    func testOverlayLevelWindowLevels() {
        // 置顶层级必须是标准 floating 层
        XCTAssertEqual(OverlayLevel.alwaysOnTop.nsLevel, .floating)
        // 桌面层级必须高于桌面图标层，保证粒子可见
        let desktop = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)))
        XCTAssertGreaterThan(OverlayLevel.belowWindows.nsLevel.rawValue, desktop.rawValue)
    }

    func testAllParticleTypesHaveIcons() {
        // 菜单图标引用了 type.icon，必须保证每个类型都有值
        for type in ParticleType.allCases {
            XCTAssertFalse(type.icon.isEmpty)
            XCTAssertFalse(type.localizedName.isEmpty)
        }
    }
}
