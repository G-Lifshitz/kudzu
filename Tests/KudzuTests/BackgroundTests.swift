import AppKit
import Metal
import QuartzCore
import SwiftUI
import XCTest
@testable import Kudzu

final class BackgroundTests: XCTestCase {
    private typealias Display = BackgroundKeeper.Display
    private let laptop = Display(frame: CGRect(x: 0, y: 0, width: 1512, height: 982), floor: 60, pixelsPerPoint: 2)
    private let ultrawide = Display(frame: CGRect(x: 1512, y: -200, width: 3440, height: 1440), floor: 0, pixelsPerPoint: 1)
    private let portrait = Display(frame: CGRect(x: -1440, y: 0, width: 1440, height: 2560), floor: 0, pixelsPerPoint: 1)

    /// Never on the screen.
    private var shown: [NSWindow] = []
    private func keeper() -> BackgroundKeeper { BackgroundKeeper { [unowned self] in shown.append($0) } }
    private func pictures(_ w: BackgroundWindow) -> [CALayer] { w.contentView?.layer?.sublayers?.first?.sublayers ?? [] }

    func testOffUntilAskedForAndRemembered() throws {
        let name = "app.kudzu.tests.background", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        store.removePersistentDomain(forName: name)
        let s = Settings(store: store)
        XCTAssertFalse(s.background)
        var changes = 0
        s.onChange = { changes += 1 }
        s.background = true
        XCTAssertEqual(changes, 1); XCTAssertTrue(Settings(store: store).background)
        s.background = false
        XCTAssertFalse(Settings(store: store).background)
    }

    func testOffMeansNoWindowAndNoPictures() throws {
        let k = keeper()
        k.show(nil, on: [laptop])
        XCTAssertTrue(k.windows.isEmpty); XCTAssertTrue(shown.isEmpty)
        k.show((.forest, .botanical, World()), on: [laptop])
        let w = try XCTUnwrap(k.windows.first?.window)
        XCTAssertEqual(shown, [w]); XCTAssertFalse(pictures(w).isEmpty)
        k.show(nil, on: [laptop])
        XCTAssertTrue(k.windows.isEmpty); XCTAssertNil(w.vista); XCTAssertTrue(pictures(w).isEmpty, "let go of")
    }

    func testBetweenTheWallpaperAndTheIcons() {
        let w = BackgroundWindow(frame: laptop.frame), icons = Int(CGWindowLevelForKey(.desktopIconWindow))
        XCTAssertLessThan(w.level.rawValue, icons)
        XCTAssertGreaterThan(w.level.rawValue, Int(CGWindowLevelForKey(.desktopWindow)) + 1, "the Dock has a window there")
        XCTAssertTrue(w.ignoresMouseEvents, "clicks are Finder's"); XCTAssertFalse(w.canBecomeKey)
        XCTAssertTrue(w.collectionBehavior.isSuperset(of: [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]))
    }

    func testFillsEveryDisplayAtItsOwnSize() {
        let k = keeper(), all = [laptop, ultrawide, portrait]
        for style in ArtStyle.allCases {
            k.show((.autumn, style, World()), on: all)
            XCTAssertEqual(k.windows.map(\.window.frame), all.map(\.frame))
            for (d, w) in k.windows {
                let layers = pictures(w), whole = CGRect(origin: .zero, size: d.frame.size)
                XCTAssertTrue(layers[0].frame.contains(whole), "\(style): the sky leaves nothing out")
                let land = layers.last!, image = land.contents as! CGImage
                XCTAssertEqual(land.frame.minY, 0, accuracy: PlantPainter.block); XCTAssertGreaterThanOrEqual(land.frame.width, whole.width)
                if style != .pixel { XCTAssertEqual(Double(image.width), Double(whole.width) * d.pixelsPerPoint, accuracy: 1, "sharp") }
            }
        }
        // The Dock grew: the same window, another picture. A display left: so does its window.
        let w = k.windows[0].window, before = w.vista
        k.show((.autumn, .pixel, World()), on: [Display(frame: laptop.frame, floor: 90, pixelsPerPoint: 2)])
        XCTAssertEqual(k.windows.count, 1); XCTAssertTrue(k.windows[0].window === w); XCTAssertNotEqual(w.vista, before); XCTAssertEqual(shown.count, 3)
    }

    func testDrawsOnlyWhenSomethingChanged() {
        let k = keeper(), small = Display(frame: CGRect(x: 0, y: 0, width: 400, height: 300), floor: 0, pixelsPerPoint: 1)
        var world = World()
        k.show((.spring, .botanical, world), on: [small])
        let before = pictures(k.windows[0].window)
        world.hot = true; world.webs = 2; world.crowded = true
        k.show((.spring, .botanical, world), on: [small])
        XCTAssertEqual(pictures(k.windows[0].window), before, "none of that shows in it")
        world.light = .night
        k.show((.spring, .botanical, world), on: [small], fading: true)
        XCTAssertNotEqual(pictures(k.windows[0].window), before)
        XCTAssertTrue(pictures(k.windows[0].window).allSatisfy { ($0.animationKeys() ?? []).isEmpty }, "it's still")
    }

    // MARK: Pictures

    private func image(_ v: Vista) throws -> CGImage {
        let b = try XCTUnwrap(Brush(width: v.size.width, height: v.size.height, scale: 1)); v.paint(b)
        return try XCTUnwrap(b.image)
    }
    private func pixels(_ i: CGImage) throws -> [UInt8] { [UInt8](try XCTUnwrap(i.dataProvider?.data) as Data) }
    private static func brightness(_ p: ArraySlice<UInt8>) -> Double {
        let c = p.prefix(3).map { v -> Double in let s = Double(v) / 255; return s <= 0.04045 ? s / 12.92 : pow((s + 0.055) / 1.055, 2.4) }
        return 0.2126 * c[0] + 0.7152 * c[1] + 0.0722 * c[2]
    }

    /// Finder writes in white with a shadow, so this is on top of what the shadow does.
    func testEverySceneryIsItsOwnAndNamesCanBeReadOnIt() throws {
        var seen: Set<[UInt8]> = []
        for scene in Kudzu.Scene.allCases {
            for style in ArtStyle.allCases {
                for light in World.Light.allCases {
                    let v = Vista(scene: scene, style: style, size: CGSize(width: 480, height: 300), pixelsPerPoint: 1, light: light), p = try pixels(image(v))
                    XCTAssertTrue(seen.insert(p).inserted, "\(scene) \(style) \(light) looks like another")
                    XCTAssertTrue(stride(from: 3, to: p.count, by: 4).allSatisfy { p[$0] == 255 }, "\(scene) \(style) has holes")
                    let all = stride(from: 0, to: p.count, by: 4 * 7).map { Self.brightness(p[$0..<$0 + 3]) }.sorted(), brightest = all[all.count * 97 / 100]
                    XCTAssertGreaterThan(1.05 / (brightest + 0.05), light == .night ? 7 : 1.9, "\(scene) \(style) \(light)")
                }
            }
        }
    }

    /// Without noise, dark skies have stripes as wide as a hand on a large display.
    func testNoStripesInANightSky() throws {
        let v = Vista(scene: .jungle, style: .botanical, size: CGSize(width: 600, height: 1600), light: .night), sky = try XCTUnwrap(v.pieces().first?.image)
        let p = try pixels(sky), w = sky.width
        // Now and then a row is exactly one shade.
        let plain = (0..<500).filter { y in Set((0..<w).map { p[(y * w + $0) * 4 + 1] }).count == 1 }
        XCTAssertLessThan(plain.count, 25, "\(plain)")
    }

    func testLowBatteryShowsOnWhatGrows() throws {
        for scene in Kudzu.Scene.allCases {
            var v = Vista(scene: scene, style: .paper, size: CGSize(width: 400, height: 300), pixelsPerPoint: 1)
            let well = try pixels(image(v)); v.thirsty = true
            let same = try pixels(image(v)) == well
            XCTAssertEqual(same, [.desert, .summer].contains(scene), "\(scene)")
        }
    }

    func testSharedPictureShowsItUnlessTheWallpaperIsAskedFor() throws {
        var c = PostcardTests.card(.forest, effects: [])
        let plain = try pixels(XCTUnwrap(c.image(pixelsPerPoint: 1)))
        c.scenic = true
        let scenic = try pixels(XCTUnwrap(c.image(pixelsPerPoint: 1)))
        XCTAssertNotEqual(plain, scenic)
        let red = try XCTUnwrap(Brush(size: 8, scale: 1)); red.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 8, height: 8), transform: nil), .hex(0xFF0000))
        c.wallpaper = red.image
        XCTAssertEqual(Array(try pixels(XCTUnwrap(c.image(pixelsPerPoint: 1)))[0..<3]), [255, 0, 0])
    }

    func testKeepsMemoryInBoundsOn5K() {
        for style in ArtStyle.allCases {
            let v = Vista(scene: .forest, style: style, size: CGSize(width: 2560, height: 1440), floor: 70, pixelsPerPoint: 2), start = Date(), list = v.pieces()
            let megabytes = Double(list.reduce(0) { $0 + $1.image.bytesPerRow * $1.image.height }) / 1_048_576
            print("5K \(style): \(String(format: "%.1f", megabytes)) MB in \(list.count) pieces, \(String(format: "%.2f", Date().timeIntervalSince(start))) s")
            XCTAssertLessThan(megabytes, 40, "a whole picture would be 56")
        }
    }

    /// The window's own layers, put together by Core Animation away from the screen, look like the shared picture.
    func testLayersLookLikeThePicture() throws {
        for style in ArtStyle.allCases {
            let size = CGSize(width: 600, height: 400), k = keeper()
            k.show((.desert, style, World()), on: [Display(frame: CGRect(origin: .zero, size: size), floor: 30, pixelsPerPoint: 1)])
            let device = try XCTUnwrap(MTLCreateSystemDefaultDevice()), about = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 600, height: 400, mipmapped: false)
            about.usage = [.renderTarget, .shaderRead]; about.storageMode = .shared
            let texture = try XCTUnwrap(device.makeTexture(descriptor: about)), layer = try XCTUnwrap(k.windows[0].window.contentView?.layer?.sublayers?.first)
            let queue = try XCTUnwrap(device.makeCommandQueue())
            let all = CALayer(); all.frame = CGRect(origin: .zero, size: size); layer.removeFromSuperlayer(); all.addSublayer(layer)
            let renderer = CARenderer(mtlTexture: texture, options: [kCARendererMetalCommandQueue: queue, kCARendererColorSpace: CGColorSpace(name: CGColorSpace.sRGB)!])
            renderer.layer = all; renderer.bounds = all.bounds
            CATransaction.flush()
            renderer.beginFrame(atTime: CACurrentMediaTime(), timeStamp: nil); renderer.addUpdate(all.bounds); renderer.render(); renderer.endFrame()
            // Waits until it's drawn.
            let last = try XCTUnwrap(queue.makeCommandBuffer()); last.commit(); last.waitUntilCompleted()
            var drawn = [UInt8](repeating: 0, count: 600 * 400 * 4)
            texture.getBytes(&drawn, bytesPerRow: 2400, from: MTLRegionMake2D(0, 0, 600, 400), mipmapLevel: 0)
            let wanted = try pixels(image(Vista(scene: .desert, style: style, size: size, floor: 30, pixelsPerPoint: 1)))
            func off(_ row: (Int) -> Int) -> Double {
                var sum = 0
                for y in 0..<400 { for x in 0..<600 { let a = (row(y) * 600 + x) * 4, b = (y * 600 + x) * 4; sum += abs(Int(drawn[a + 2]) - Int(wanted[b])) + abs(Int(drawn[a + 1]) - Int(wanted[b + 1])) + abs(Int(drawn[a]) - Int(wanted[b + 2])) } }
                return Double(sum) / 720_000
            }
            // Which end is up depends on the texture.
            XCTAssertLessThan(min(off { $0 }, off { 399 - $0 }), 2, "\(style)")
        }
    }

    func testGivesTheMemoryBack() throws {
        func used() throws -> Double { try XCTUnwrap(EnergyMeter.usage()).megabytes }
        let k = keeper(), large = Display(frame: CGRect(x: 0, y: 0, width: 2560, height: 1440), floor: 70, pixelsPerPoint: 2)
        autoreleasepool { k.show((.forest, .paper, World()), on: [large]) }
        let on = try used()
        autoreleasepool { k.show(nil, on: []) }
        shown = []
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        let off = try used()
        print("5K paper: \(String(format: "%.0f MB on, %.0f MB off", on, off))")
        XCTAssertLessThan(off, on - 20)
    }

    /// The page with its switch, without a window.
    @MainActor func testSettingsSample() throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_BACKGROUNDS"] else { throw XCTSkip("no KUDZU_BACKGROUNDS") }
        let name = "app.kudzu.tests.background-page", store = try XCTUnwrap(UserDefaults(suiteName: name)), page = SettingsWindow.Page.scenery
        defer { store.removePersistentDomain(forName: name) }
        let view = NSHostingView(rootView: SettingsPage(settings: Settings(store: store), page: page).frame(width: 600, height: page.height).background(Color(nsColor: .windowBackgroundColor)))
        view.appearance = NSAppearance(named: .aqua); view.frame = CGRect(x: 0, y: 0, width: 600, height: page.height)
        view.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: rep)
        try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: "\(path)/settings.png"))
    }

    // MARK: To look at

    /// A desktop with the ground, icons and white names: KUDZU_BACKGROUNDS=/tmp/look swift test --filter BackgroundTests/testSamples
    static func desktop(_ scene: Kudzu.Scene, _ style: ArtStyle, _ light: World.Light, _ size: CGSize, scale: Double, thirsty: Bool = false) -> CGImage? {
        var card = PostcardTests.card(scene, style, light: light, days: 60, size: size); card.scenic = true
        if thirsty { var w = World(light: light); w.thirsty = true; card = Postcard(size: size, icons: card.icons, scene: scene, style: style, world: w, effects: .all, garden: Garden(), scenic: true) }
        guard let picture = card.image(pixelsPerPoint: scale), let b = Brush(width: size.width, height: size.height, scale: scale) else { return nil }
        b.draw(picture, x: 0, y: 0, width: size.width, height: size.height)
        for (i, icon) in card.icons.enumerated() { ReadmePictures.text(b, ["Old drafts", "Taxes 2019", "Screenshots", "To sort", "Holiday", "Backup", "Notes", "Archive"][i], x: icon.frame.midX, y: icon.frame.maxY + 4, size: 12) }
        return b.image
    }

    private func sheet(_ name: String, _ columns: Int, _ cell: CGSize, _ list: [(String, CGImage?)]) throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_BACKGROUNDS"] else { throw XCTSkip("no KUDZU_BACKGROUNDS") }
        let gap = 10.0, rows = (list.count + columns - 1) / columns
        let b = try XCTUnwrap(Brush(width: (cell.width + gap) * Double(columns) + gap, height: (cell.height + 24 + gap) * Double(rows) + gap, scale: 1))
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: b.ctx.width, height: b.ctx.height), transform: nil), .hex(0x22262B))
        b.ctx.interpolationQuality = .high
        for (i, (title, image)) in list.enumerated() {
            let x = gap + Double(i % columns) * (cell.width + gap), y = gap + Double(i / columns) * (cell.height + 24 + gap)
            ReadmePictures.text(b, title, x: x + cell.width / 2, y: y + 2, size: 14)
            let i = try XCTUnwrap(image), k = min(cell.width / Double(i.width), cell.height / Double(i.height)), w = Double(i.width) * k, h = Double(i.height) * k
            b.draw(i, x: x + (cell.width - w) / 2, y: y + 24 + (cell.height - h) / 2, width: w, height: h)
        }
        try NSBitmapImageRep(cgImage: XCTUnwrap(b.image)).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(path)/\(name).png"))
    }

    func testSamples() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_BACKGROUNDS"] != nil else { throw XCTSkip("no KUDZU_BACKGROUNDS") }
        let size = CGSize(width: 1512, height: 945), cell = CGSize(width: 756, height: 472)
        for light in [World.Light.day, .night] {
            try sheet("sceneries-\(light)", 2, cell, Kudzu.Scene.allCases.map { ("\($0.title), \(light)", Self.desktop($0, .botanical, light, size, scale: 1)) })
        }
        for style in [ArtStyle.paper, .pixel] {
            try sheet("style-\(style)", 4, CGSize(width: 504, height: 315), [World.Light.day, .night].flatMap { l in Kudzu.Scene.allCases.map { ("\($0.title), \(style.title), \(l)", Self.desktop($0, style, l, size, scale: 1)) } })
        }
        try sheet("dawn-dusk", 4, CGSize(width: 504, height: 315), [World.Light.dawn, .dusk].flatMap { l in Kudzu.Scene.allCases.map { ("\($0.title), \(l)", Self.desktop($0, .botanical, l, size, scale: 1)) } })
    }

    /// Every pixel of a sharp display.
    func testCloseUps() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_BACKGROUNDS"] != nil else { throw XCTSkip("no KUDZU_BACKGROUNDS") }
        let list = [(Kudzu.Scene.forest, ArtStyle.botanical, World.Light.day), (.snow, .botanical, .day), (.desert, .paper, .day), (.spring, .pixel, .day), (.jungle, .botanical, .night), (.autumn, .paper, .night)]
        try sheet("close-ups", 2, CGSize(width: 1000, height: 700), list.map { s, style, l in
            ("\(s.title), \(style.title), \(l)", Self.desktop(s, style, l, CGSize(width: 1512, height: 982), scale: 2)?.cropping(to: CGRect(x: 2024 - 1000, y: 1964 - 700, width: 1000, height: 700)))
        })
        try sheet("names", 2, CGSize(width: 700, height: 560), [(Kudzu.Scene.desert, ArtStyle.botanical, World.Light.day), (.snow, .paper, .day), (.summer, .pixel, .day), (.autumn, .botanical, .night)].map { s, style, l in
            ("\(s.title), \(style.title), \(l)", Self.desktop(s, style, l, CGSize(width: 1512, height: 982), scale: 2)?.cropping(to: CGRect(x: 3024 - 700, y: 400, width: 700, height: 560)))
        })
    }

    func testSizeSamples() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_BACKGROUNDS"] != nil else { throw XCTSkip("no KUDZU_BACKGROUNDS") }
        try sheet("ultrawide", 1, CGSize(width: 1720, height: 720), [Kudzu.Scene.forest, .desert, .summer].map { ("\($0.title), 3440 × 1440", Self.desktop($0, .botanical, .day, CGSize(width: 3440, height: 1440), scale: 1)) })
        try sheet("portrait", 4, CGSize(width: 480, height: 853), [Kudzu.Scene.jungle, .snow, .ocean, .autumn].map { ("\($0.title), 1440 × 2560", Self.desktop($0, .botanical, .day, CGSize(width: 1440, height: 2560), scale: 1)) })
        try sheet("low-battery", 2, CGSize(width: 756, height: 472), [Kudzu.Scene.jungle, .spring, .autumn, .snow].map { ("\($0.title), low battery", Self.desktop($0, .botanical, .day, CGSize(width: 1512, height: 945), scale: 1, thirsty: true)) })
    }
}
