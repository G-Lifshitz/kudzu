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
