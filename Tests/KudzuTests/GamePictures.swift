import AppKit
import XCTest
@testable import Kudzu

/// Pictures of the Games sceneries, to look at. Set KUDZU_GAMES to a folder.
final class GamePictures: XCTestCase {
    private func save(_ b: Brush, _ name: String) throws {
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
