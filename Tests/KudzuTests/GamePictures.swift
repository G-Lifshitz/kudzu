import AppKit
import Metal
import QuartzCore
import XCTest
@testable import Kudzu

/// Pictures of the Games sceneries, to look at. Set KUDZU_GAMES to a folder.
final class GamePictures: XCTestCase {
    func save(_ b: Brush, _ name: String) throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_GAMES"] else { throw XCTSkip("no KUDZU_GAMES") }
        try XCTUnwrap(NSBitmapImageRep(cgImage: XCTUnwrap(b.image)).representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path).appendingPathComponent(name + ".png"))
    }

    /// Every piece in every style.
    private func sheet(_ name: String, _ sky: UInt32, _ pieces: [(Double, (Brush, ArtStyle) -> Void)]) throws {
        let wide = pieces.map(\.0).reduce(0, +), h = 150.0, b = try XCTUnwrap(Brush(width: wide, height: h * 3, scale: 2))
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: wide, height: h * 3), transform: nil), .hex(sky))
        for (row, style) in ArtStyle.allCases.enumerated() {
            var x = 0.0
            for (w, draw) in pieces {
                let art = try XCTUnwrap(PixelArt.draw(width: w, height: h, origin: 0, style: style, scale: 2, colors: PixelArt.games) { c in c.ctx.translateBy(x: w / 2, y: h - 8); draw(c, style) })
                b.draw(art, x: x, y: Double(row) * h, width: w, height: h); x += w
            }
        }
        try save(b, name)
    }

    func testBombsitePieces() throws {
        try sheet("bombsite-pieces", 0x8FA9B4, [
            (200, { b, s in BombsitePainter.arch(b, 0, 0, 180, 130, s) }),
            (70, { b, s in BombsitePainter.crate(b, 0, 0, 54, s) }), (70, { b, s in BombsitePainter.crate(b, 0, 0, 40, s, open: true) }),
            (90, { b, s in BombsitePainter.sandbags(b, 0, 0, 26, 3, rows: 2, s) }), (60, { b, s in BombsitePainter.drum(b, 0, 0, 54, BombsitePainter.rust, s, striped: true) }),
            (90, { b, s in BombsitePainter.wire(b, pt(-35, -12), pt(35, -12), 11, s) }), (70, { b, s in BombsitePainter.bush(b, 0, 0, 52, s, seed: 4) }),
            (40, { b, s in b.ctx.translateBy(x: 0, y: -14); BombsitePainter.tire(b, s) }), (40, { b, s in BombsitePainter.tin(b, 0, 0, 17, s) }),
            (56, { b, s in BombsitePainter.cat(b, s, blink: false, chew: 0) }), (56, { b, s in BombsitePainter.cat(b, s, blink: false, chew: 1) }), (56, { b, s in BombsitePainter.cat(b, s, blink: true, chew: 0, look: 1) }),
            (74, { b, s in BombsitePainter.runningCat(b, s, gathered: false) }), (74, { b, s in BombsitePainter.runningCat(b, s, gathered: true) }),
        ])
    }

    func testBlocksPieces() throws {
        var list: [(Double, (Brush, ArtStyle) -> Void)] = [
            (130, { b, s in b.ctx.translateBy(x: -60, y: -108); BlocksPainter.swirl(b, 0, s); BlocksPainter.frame(b, s) }),
            (110, { b, s in BlocksPainter.tree(b, 0, 0, 120, s) }), (70, { b, s in BlocksPainter.tree(b, 0, 0, 70, s, seed: 2) }),
            (60, { b, s in BlocksPainter.sod(b, -12, 0, 24, s); BlocksPainter.cube(b, 13, 0, 24, BlocksPainter.slate, s, flecks: BlocksPainter.copper.light) }),
            (40, { b, s in BlocksPainter.mushroom(b, 0, 0, 22, s) }), (50, { b, s in BlocksPainter.crystals(b, 0, 0, 40, s) }),
            (64, { b, s in BlocksPainter.dispenser(b, s) }), (34, { b, s in b.ctx.translateBy(x: 0, y: -14); BlocksPainter.arrow(b, s) }),
        ]
        for m in BlocksPainter.Monster.allCases { for t in BlocksPainter.Stride.allCases { list.append((52, { b, s in BlocksPainter.monster(b, m, t, s) })) } }
        list += [(52, { b, s in BlocksPainter.dog(b, s, blink: false, chew: 0) }), (52, { b, s in BlocksPainter.dog(b, s, blink: true, chew: 0, look: 1) }), (52, { b, s in BlocksPainter.dog(b, s, blink: false, chew: 1) }),
                 (64, { b, s in BlocksPainter.runningDog(b, s, gathered: false) }), (64, { b, s in BlocksPainter.runningDog(b, s, gathered: true) }), (30, { b, s in BlocksPainter.bone(b, 0, -8, 18, s) }), (20, { b, s in BlocksPainter.gem(b, 0, -6, 10, s) })]
        try sheet("blocks-pieces", 0x8FA9B4, list)
    }

    func testBlocksFiles() throws { try files("blocks-files", 0x8FA9B4) { b, p, g, s, bloom in
        if let bloom { BlocksPainter.burst(b, p, bloom, s) } else { BlocksPainter.growth(b, p, g, s) }
    } }

    func testLawnPieces() throws {
        var list: [(Double, (Brush, ArtStyle) -> Void)] = [
            (190, { b, s in LawnPainter.cottage(b, 0, 0, 160, 136, s) }), (130, { b, s in LawnPainter.fence(b, 0, 0, 7, 40, s) }), (50, { b, s in LawnPainter.letterbox(b, 0, 0, 52, s) }),
            (56, { b, s in LawnPainter.trumpet(b, s) }), (56, { b, s in LawnPainter.trumpet(b, s, kick: 1) }), (56, { b, s in LawnPainter.bramble(b, 0, 0, 44, s) }), (60, { b, s in LawnPainter.mower(b, s) }),
        ]
        for i in 0..<3 { list.append((48, { b, s in LawnPainter.grave(b, 0, 0, 40, i, s) })) }
        for who in ZombiePainter.Neighbour.allCases { for p in ZombiePainter.Pose.allCases { list.append((58, { b, s in ZombiePainter.zombie(b, who, p, s) })) } }
        list += [(40, { b, s in ZombiePainter.hand(b, 0, 0, 30, lean: 0.2, s) }), (40, { b, s in LawnPainter.turnip(b, 0, 0, 12, s) }), (26, { b, s in LawnPainter.worm(b, 0, -5, 18, s) }), (20, { b, s in b.ctx.translateBy(x: 0, y: -8); LawnPainter.seed(b, s) })]
        list += [(50, { b, s in LawnPainter.mole(b, s, blink: false, chew: 0) }), (50, { b, s in LawnPainter.mole(b, s, blink: true, chew: 0, look: 1) }), (50, { b, s in LawnPainter.mole(b, s, blink: false, chew: 1) }),
                 (60, { b, s in LawnPainter.runningMole(b, s, gathered: false) }), (60, { b, s in LawnPainter.runningMole(b, s, gathered: true) })]
        try sheet("lawn-pieces", 0x8FA9B4, list)
    }

    func testLawnFiles() throws { try files("lawn-files", 0x8FA9B4) { b, p, g, s, bloom in
        if let bloom { LawnPainter.burst(b, p, bloom, s) } else { LawnPainter.growth(b, p, g, s) }
    } }

    static let scenes = Scene.allCases.filter(\.isGame)

    /// Whole desktops, by day and night.
    func testDesktops() throws {
        for scene in Self.scenes { for (style, light) in [(ArtStyle.botanical, World.Light.day), (.botanical, .night), (.paper, .day), (.pixel, .day)] {
            var card = PostcardTests.card(scene, style, light: light, size: CGSize(width: 1512, height: 860)), garden = Garden()
            garden[scene] = [0.16, 0.3, 0.62, 0.84].enumerated().map { .init(x: $1, down: 14, seed: UInt32($0 * 5 + 2)) }
            for (i, days) in [120, 20, 45].enumerated() { garden.add(Relic(x: [0.21, 0.7, 0.8][i], down: 3, days: days, seed: 9)) }
            card.garden = garden; garden = Garden()
            let image = try XCTUnwrap(card.image(pixelsPerPoint: 1.6)), b = try XCTUnwrap(Brush(width: Double(image.width), height: Double(image.height), scale: 1))
            b.draw(image, x: 0, y: 0, width: Double(image.width), height: Double(image.height))
            try save(b, "desktop-\(scene)-\(style)-\(light)")
        } }
    }

    /// Finds, relics, plants, food, runners and what lies on windows.
    func testSmallThings() throws {
        for scene in Self.scenes {
            let w = 1300.0, h = 230.0, b = try XCTUnwrap(Brush(width: w, height: h * 3, scale: 2))
            b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: w, height: h * 3), transform: nil), .hex(0x8FA9B4))
            for (row, style) in ArtStyle.allCases.enumerated() {
                let y = Double(row) * h
                for (i, f) in Find.all(in: scene).enumerated() { b.draw(try XCTUnwrap(FindPainter.picture(f, style: style, scale: 2)), x: Double(i) * 90, y: y + 10, width: 84, height: 76) }
                for rank in Relic.Rank.allCases { b.draw(try XCTUnwrap(RelicPainter.picture(rank, scene, seed: 9, style: style, scale: 2)), x: 280 + Double(rank.rawValue) * 100, y: y, width: 96, height: 88) }
                for i in 0..<6 { b.draw(try XCTUnwrap(SproutPainter.sprout(scene, seed: UInt32(i * 5 + 2), style: style, scale: 2)), x: 690 + Double(i) * 80, y: y + 14, width: 76, height: 72) }
                b.draw(try XCTUnwrap(SproutPainter.food(scene, style: style, scale: 2)), x: 1180, y: y + 50, size: 24); b.draw(try XCTUnwrap(SproutPainter.treat(scene, style: style, scale: 2)), x: 1210, y: y + 50, size: 24)
                if let r = BackdropPainter.roller(scene, style, scale: 3) { b.draw(r, x: 1240, y: y + 30, size: 50) }
                b.draw(try XCTUnwrap(PerchPainter.strip(scene, width: 700, level: 1, seed: 9, style: style, scale: 2)), x: 10, y: y + 110, width: 700, height: 44)
                b.draw(try XCTUnwrap(PerchPainter.strip(scene, width: 700, level: 0.45, seed: 9, style: style, scale: 2)), x: 10, y: y + 170, width: 700, height: 44)
                b.draw(try XCTUnwrap(WorldPainter.animal(scene, hat: true, style: style, scale: 2)), x: 720, y: y + 110, width: 72, height: 74); b.draw(try XCTUnwrap(WorldPainter.animal(scene, asleep: true, style: style, scale: 2)), x: 790, y: y + 132, width: 72, height: 52)
                b.draw(try XCTUnwrap(BackdropPainter.preview(scene, style: style, width: 172, height: 112, scale: 2)), x: 890, y: y + 104, width: 172, height: 112)
                if let g = WorldPainter.glow(scene, style: style, scale: 2) { b.draw(g, x: 1080, y: y + 130, width: 64, height: 48) }
            }
            try save(b, "small-\(scene)")
        }
    }

    func testFighters() throws {
        var list: [(Double, (Brush, ArtStyle) -> Void)] = []
        for team in FighterPainter.Team.allCases { for pose in FighterPainter.Pose.allCases { list.append((54, { b, s in FighterPainter.fighter(b, team, pose, s) })) } }
        for i in 0..<4 { list.append((76, { b, s in FighterPainter.cover(b, i, s) })) }
        list += [(40, { b, s in FighterPainter.bomb(b, s) }), (70, { b, s in FighterPainter.mark(b, s) }), (30, { b, s in b.ctx.translateBy(x: 0, y: -12); FighterPainter.flash(b, s) }), (40, { b, s in b.ctx.translateBy(x: 0, y: -16); FighterPainter.poof(b, s) }), (110, { b, s in b.ctx.translateBy(x: 0, y: -46); FighterPainter.blast(b, s) }), (50, { b, s in b.ctx.translateBy(x: 0, y: -20); FighterPainter.smoke(b, s) }), (60, { b, s in FighterPainter.fireDrum(b, s) })]
        try sheet("fighters", 0x8FA9B4, list)
    }

    func testBombsiteFiles() throws { try files("bombsite-files", 0x8FA9B4) { b, p, g, s, bloom in
        if let bloom { BombsitePainter.burst(b, p, bloom, s) } else { BombsitePainter.growth(b, p, g, s) }
    } }

    private func files(_ name: String, _ sky: UInt32, _ draw: @escaping (Brush, Plant, Growth, ArtStyle, Double?) -> Void) throws {
        let one = try XCTUnwrap(Brush(size: 64, scale: 4)); BackdropPainter.folder(one)
        let icon = try XCTUnwrap(one.image), shape = try XCTUnwrap(IconShape(icon)), cell = 150.0
        let list: [(Int, Double?)] = [(8, nil), (20, nil), (45, nil), (90, nil), (130, nil), (400, nil), (130, 0.2), (130, 0.5)]
        let b = try XCTUnwrap(Brush(width: cell * 8, height: cell * 3, scale: 2))
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: cell * 8, height: cell * 3), transform: nil), .hex(sky))
        for (row, style) in ArtStyle.allCases.enumerated() { for (i, (days, bloom)) in list.enumerated() {
            let x = Double(i) * cell + 43, y = Double(row) * cell + 54
            b.draw(icon, x: x, y: y, size: 64)
            let art = try XCTUnwrap(PixelArt.draw(width: PlantPainter.box, height: PlantPainter.box, origin: PlantPainter.padding, style: style, scale: 2, colors: PixelArt.games) { draw($0, Plant(seed: UInt32(40 + i), shape: shape), Growth(days: days), style, bloom) })
            b.draw(art, x: x - PlantPainter.padding, y: y - PlantPainter.padding, size: PlantPainter.box)
        } }
        try save(b, name)
    }
}

/// Draws layers with their animations at a moment, into a picture and never on a screen.
final class OffScreen {
    private let texture: MTLTexture, queue: MTLCommandQueue, renderer: CARenderer, w: Int, h: Int
    init?(_ layers: [CALayer], size: CGSize, sky: CGColor) {
        w = Int(size.width); h = Int(size.height)
        guard let device = MTLCreateSystemDefaultDevice() else { return nil }
        let d = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        d.usage = [.renderTarget, .shaderRead]; d.storageMode = .shared
        guard let t = device.makeTexture(descriptor: d), let q = device.makeCommandQueue() else { return nil }
        texture = t; queue = q; renderer = CARenderer(mtlTexture: t, options: [kCARendererMetalCommandQueue: q])
        let root = CALayer()
        root.frame = CGRect(origin: .zero, size: size); root.backgroundColor = sky; layers.forEach(root.addSublayer)
        renderer.layer = root; renderer.bounds = root.frame
        CATransaction.flush()
    }
    func picture(at time: CFTimeInterval) -> CGImage? {
        renderer.beginFrame(atTime: time, timeStamp: nil); renderer.addUpdate(renderer.bounds); renderer.render(); renderer.endFrame()
        // It has to be finished before it's read.
        if let last = queue.makeCommandBuffer() { last.commit(); last.waitUntilCompleted() }
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        // The bottom row comes first.
        var turned: [UInt8] = []
        for y in (0..<h).reversed() { turned += bytes[y * w * 4..<(y + 1) * w * 4] }
        guard let data = CGDataProvider(data: Data(turned) as CFData) else { return nil }
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue), provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }
}

extension GamePictures {
    /// Moments of one scene under each other, the bottom of the desktop only.
    func film(_ name: String, _ scene: Scene, _ act: String, _ times: [Double], style: ArtStyle = .botanical, light: World.Light = .day) throws {
        let size = CGSize(width: 900, height: 210)
        let stage = Backdrop(scene, style, size: size, floor: 6, pixelsPerPoint: 1, world: World(light: light), effects: Effects.all.subtracting([.residents, .roller, .drift]))
        stage.show([]) { $0 }
        stage.setMoving(true)
        guard let off = OffScreen([stage.back, stage.front], size: size, sky: light == .night ? .hex(0x26344A) : .hex(0xA9B7AE)) else { throw XCTSkip("no Metal") }
        let from = CACurrentMediaTime()
        _ = try XCTUnwrap(stage.game?.perform(act)); CATransaction.flush()
        let b = try XCTUnwrap(Brush(width: 900, height: 160 * Double(times.count), scale: 1))
        for (i, t) in times.enumerated() {
            let p = try XCTUnwrap(off.picture(at: from + t))
            b.isolated { b.ctx.clip(to: CGRect(x: 0, y: Double(i) * 160, width: 900, height: 158)); b.draw(p, x: 0, y: Double(i) * 160 - 50, width: 900, height: 210) }
        }
        try save(b, name)
        stage.setMoving(false)
    }

    func testShootoutFrames() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_GAMES"] != nil else { throw XCTSkip("no KUDZU_GAMES") }
        try film("film-exchange", .bombsite, "exchange", [0.3, 0.7, 0.85, 1.0, 1.5, 2.0, 2.15, 2.6, 3.0, 3.4])
        try film("film-dash", .bombsite, "dash", [0.4, 0.8, 1.1, 1.6, 2.2, 2.6, 3.4, 4.4])
        try film("film-bomb", .bombsite, "bomb", [0.8, 1.8, 3.0, 5.0, 7.5, 10.5, 11.6, 11.8, 12.1, 12.5, 13.4, 14.6])
    }

    func testPortalFrames() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_GAMES"] != nil else { throw XCTSkip("no KUDZU_GAMES") }
        try film("film-grumble", .blocks, "grumble", [0.4, 0.8, 1.2, 1.8, 2.6, 3.4, 4.2, 5, 5.8, 6.6, 7.4, 8.2])
        try film("film-stilts", .blocks, "stilts", [0.9, 2, 3, 3.6, 4.2, 4.8, 5.4, 6.2], style: .pixel)
        try film("film-gift", .blocks, "gift", [2, 3.6, 4, 4.4, 4.8, 5.2, 6, 7.5, 8.2], light: .night)
    }

    /// The dog keeps its own time, so this one is filmed as it happens.
    func testLawnFrames() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_GAMES"] != nil else { throw XCTSkip("no KUDZU_GAMES") }
        try film("film-siege", .lawn, "siege", [0.4, 1.2, 2, 4, 5.6, 6, 8, 9.4, 9.8, 10.3, 11, 12.5])
        try film("film-mow", .lawn, "mow", [1.4, 3, 6, 8.4, 9.2, 9.8, 10.4, 11, 12, 13.5], style: .pixel)
        try film("film-horde", .lawn, "horde", [2, 4, 6, 8, 9, 10, 11, 12, 13], light: .night)
        try film("film-smell", .lawn, "smell", [3, 6, 7.5, 8, 9, 10, 11, 12, 13])
        try film("film-trip", .lawn, "trip", [3, 6, 7, 7.4, 8, 8.8, 9.4, 10])
    }

    func testDogSeesItOff() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_GAMES"] != nil else { throw XCTSkip("no KUDZU_GAMES") }
        let size = CGSize(width: 900, height: 210), stage = Backdrop(.blocks, .botanical, size: size, floor: 6, pixelsPerPoint: 1, world: World(), effects: Effects.all.subtracting([.drift]))
        stage.show([]) { $0 }; stage.setMoving(true)
        guard let off = OffScreen([stage.back, stage.front], size: size, sky: .hex(0xA9B7AE)) else { throw XCTSkip("no Metal") }
        _ = try XCTUnwrap(stage.game?.perform("seenOff"))
        let from = Date(), times = [2.0, 3.6, 4.4, 5, 5.5, 6, 6.5, 7, 8], b = try XCTUnwrap(Brush(width: 900, height: 160 * Double(times.count), scale: 1))
        for (i, t) in times.enumerated() {
            RunLoop.main.run(until: from.addingTimeInterval(t))
            let p = try XCTUnwrap(off.picture(at: CACurrentMediaTime()))
            b.isolated { b.ctx.clip(to: CGRect(x: 0, y: Double(i) * 160, width: 900, height: 158)); b.draw(p, x: 0, y: Double(i) * 160 - 50, width: 900, height: 210) }
        }
        try save(b, "film-dog")
        stage.setMoving(false)
    }

    /// What a desktop costs this process while it plays: KUDZU_COST=blocks. macOS draws it elsewhere, so that part isn't counted.
    func testCost() throws {
        guard let scene = ProcessInfo.processInfo.environment["KUDZU_COST"].flatMap(Scene.init) else { throw XCTSkip("no KUDZU_COST") }
        func used() -> (cpu: Double, memory: Double) {
            var u = rusage(); getrusage(RUSAGE_SELF, &u)
            var info = task_vm_info_data_t(), n = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
            _ = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &n) } }
            let user = Double(u.ru_utime.tv_sec) + Double(u.ru_utime.tv_usec) / 1e6, system = Double(u.ru_stime.tv_sec) + Double(u.ru_stime.tv_usec) / 1e6
            return (user + system, Double(info.phys_footprint) / 1e6)
        }
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        let empty = used(), stage = Backdrop(scene, .botanical, size: CGSize(width: 1512, height: 982), floor: 70, pixelsPerPoint: 2)
        stage.show([]) { $0 }; stage.setMoving(true)
        RunLoop.main.run(until: Date().addingTimeInterval(2))
        let from = used(), seconds = 40.0
        RunLoop.main.run(until: Date().addingTimeInterval(seconds))
        let to = used()
        print("COST \(scene): \(((to.cpu - from.cpu) / seconds * 10000).rounded() / 100)% CPU, \((to.memory - empty.memory).rounded()) MB more, \((from.cpu - empty.cpu).rounded()) s to set up")
        stage.setMoving(false)
    }
}
