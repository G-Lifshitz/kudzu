import AppKit
import XCTest
@testable import Kudzu

/// Makes the website's pictures from the app's own art: ./scripts/site-art.sh
final class WebsitePictures: XCTestCase {
    /// The ages site/script.js steps through, and how far along a bloom is in its own picture.
    static let days = [0, 8, 20, 30, 45, 90, 130], blooms = [0.1, 0.22, 0.34, 0.46, 0.58, 0.7, 0.82, 0.94]
    static let scenes: [Scene] = [.jungle, .forest, .desert, .ocean, .snow, .spring, .summer, .autumn, .bombsite, .blocks, .lawn]

    private func save(_ b: Brush, _ name: String) throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_SITE"] else { throw XCTSkip("no KUDZU_SITE") }
        try XCTUnwrap(NSBitmapImageRep(cgImage: XCTUnwrap(b.image)).representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: path).appendingPathComponent(name + ".png"))
    }

    /// Four folders across, one age or moment of a bloom per row.
    func testFolders() throws {
        guard ProcessInfo.processInfo.environment["KUDZU_SITE"] != nil else { throw XCTSkip("no KUDZU_SITE") }
        let one = try XCTUnwrap(Brush(size: 64, scale: 4)); BackdropPainter.folder(one)
        let icon = try XCTUnwrap(one.image), shape = try XCTUnwrap(IconShape(icon))
        let cell = PlantPainter.box, pad = PlantPainter.padding, edge = (cell - 64) / 2
        let growing: [(Int, PlantPainter.Moment)] = Self.days.map { ($0, .still) }
        let blooming: [(Int, PlantPainter.Moment)] = Self.blooms.map { (130, .bloom(t: $0, squirrel: true)) }
        // Two pictures, as browsers are slow to show one that's very tall.
        for scene in Self.scenes { for (name, moments) in [("folders", growing), ("bloom", blooming)] {
            let b = try XCTUnwrap(Brush(width: cell * 4, height: cell * Double(moments.count), scale: 2.5))
            for (row, (days, moment)) in moments.enumerated() {
                for i in 0..<4 {
                    let x = Double(i) * cell, y = Double(row) * cell
                    b.isolated {
                        b.ctx.clip(to: CGRect(x: x, y: y, width: cell, height: cell))
                        b.draw(icon, x: x + edge, y: y + edge, size: 64)
                        let plant = Plant(seed: UInt32(40 + i), shape: shape)
                        if let art = PlantPainter.image(plant, days: days, style: .botanical, scene: scene, scale: 3, moment: moment) {
                            b.draw(art, x: x + edge - pad, y: y + edge - pad, size: PlantPainter.box)
                        }
                    }
                }
            }
            try save(b, "\(name)-\(scene)")
        } }
    }

    /// The bottom of a wide desktop, with nothing behind it.
    func testGrounds() throws {
        let w = 1800.0, h = 230.0
        for scene in Self.scenes {
            let stage = Backdrop(scene, .botanical, size: CGSize(width: w, height: 900), floor: 0, pixelsPerPoint: 1.5)
            stage.show([]) { $0 }
            let b = try XCTUnwrap(Brush(width: w, height: h, scale: 1.5))
            b.ctx.translateBy(x: 0, y: h); b.ctx.scaleBy(x: 1, y: -1)
            stage.back.render(in: b.ctx); stage.front.render(in: b.ctx)
            try save(b, "ground-\(scene)")
        }
    }
}
