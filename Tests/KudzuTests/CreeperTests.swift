import AppKit
import XCTest
@testable import Kudzu

final class CreeperTests: XCTestCase {
    private static let size = CGSize(width: 1512, height: 944)
    static let names = ["learn guitar", "sunset.png", "old receipts", "my novel.txt", "gym plan.txt", "todo.txt", "misc", "slides_final_2_really_final.txt", "untitled folder", "ideas.txt", "misc 2", "IMG_0042.png",
                        "taxes", "shopping.txt", "holiday.png", "Screenshot 2026-03-14 at 09.41.27.png", "plan b", "cv", "recipes", "a very long name nobody will ever read.txt", "wifi", "fonts", "band names", "old cv"]
    private static let ages = [210, 130, 75, 110, 340, 0, 400, 44, 160, 58, 33, 95, 300, 16, 180, 120, 90, 60, 250, 140, 70, 88, 130, 500]

    /// As Finder puts them, in columns from the right, or wherever somebody dropped them.
    static func spots(_ many: Int = 24, step: Double = 112, dropped: UInt32? = nil, days: Int? = nil) -> [Creepers.Spot] {
        var r = SeededRandom(dropped ?? 1), frames: [CGRect] = []
        for n in 0..<many {
            var f = CGRect(x: size.width - 94 - Double(n / 6) * step, y: 52 + Double(n % 6) * step, width: 64, height: 64)
            if dropped != nil { repeat { f.origin = pt(r.next(20, 1400), r.next(40, 740)) } while frames.contains { $0.insetBy(dx: -30, dy: -30).intersects(f) } }
            frames.append(f)
        }
        return frames.enumerated().map { n, f in
            let name = names[n % names.count]
            return Creepers.Spot(id: "\(n)", frame: f, name: NameTag().place(name, f), days: days ?? ages[n % ages.count], seed: stableHash(name))
        }
    }

    func testNeverTouchesAName() throws {
        for (n, spots) in ([Self.spots(), Self.spots(step: 92), Self.spots(step: 140)] + (1...12).map { Self.spots(dropped: $0) }).enumerated() {
            let vines = Creepers.grow(spots, in: Self.size)
            XCTAssertFalse(vines.isEmpty, "desktop \(n)")
            for v in vines {
                for s in spots {
                    for q in v.path { XCTAssertFalse(s.name.insetBy(dx: -2, dy: -2).contains(q), "desktop \(n), \(s.id)") }
                    for l in v.leaves { XCTAssertFalse(s.name.intersects(Creepers.box(l)), "desktop \(n), leaf on \(s.id)") }
                }
            }
        }
    }

    /// Not only where it thinks it draws, but every pixel.
    func testNothingIsDrawnOverAName() throws {
        let spots = Self.spots()
        for scene in Scene.allCases { for style in ArtStyle.allCases {
            let b = try XCTUnwrap(Brush(width: Self.size.width, height: Self.size.height, scale: 1))
            for v in Creepers.grow(spots, in: Self.size) {
                let art = try XCTUnwrap(CreeperPainter.image(v, scene: scene, style: style, scale: 1))
                b.draw(art, x: v.bounds.minX, y: v.bounds.minY, width: Double(art.width), height: Double(art.height))
            }
            let data = try XCTUnwrap(b.ctx.data).assumingMemoryBound(to: UInt8.self), row = b.ctx.bytesPerRow
            for s in spots {
                // The letters themselves. A soft shadow may reach the edge.
                let r = s.name.insetBy(dx: 5, dy: 4)
                for y in Int(r.minY)..<Int(r.maxY) { for x in Int(r.minX)..<Int(r.maxX) where data[y * row + x * 4 + 3] > 26 { return XCTFail("\(scene) \(style) over \(s.id) at \(x) \(y)") } }
            }
        } }
    }

    func testOnlyOldFilesAreJoined() {
        XCTAssertTrue(Creepers.grow(Self.spots(days: 0), in: Self.size).isEmpty)
        XCTAssertTrue(Creepers.grow(Self.spots(days: 29), in: Self.size).isEmpty)
        XCTAssertTrue(Creepers.grow(Self.spots(1, days: 400), in: Self.size).isEmpty)
        let spots = Self.spots(), fresh = Set(spots.filter { ($0.days ?? 0) < 30 }.map(\.id))
        for v in Creepers.grow(spots, in: Self.size) { XCTAssertTrue(fresh.isDisjoint(with: v.id.split(separator: " ").map(String.init))) }
    }

    func testGrowsLongerAndStaysPut() throws {
        func long(_ days: Int) -> Int { Creepers.grow(Self.spots(2, days: days), in: Self.size).first?.path.count ?? 0 }
        XCTAssertGreaterThan(long(30), 3); XCTAssertGreaterThan(long(45), long(30)); XCTAssertGreaterThan(long(60), long(45)); XCTAssertEqual(long(400), long(60))
        XCTAssertEqual(Creepers.grow(Self.spots(), in: Self.size), Creepers.grow(Self.spots().reversed(), in: Self.size), "whatever order Finder lists them in")
    }

    func testAFullDesktopIsQuick() {
        let start = Date(), vines = Creepers.grow(Self.spots(72), in: Self.size)
        XCTAssertFalse(vines.isEmpty); XCTAssertLessThan(Date().timeIntervalSince(start), 1.5)
        print("72 icons took \(Date().timeIntervalSince(start)) s")
    }

    func testTheOverlayFollows() throws {
        let view = OverlayView(screen: try XCTUnwrap(NSScreen.screens.first)), spots = Self.spots(2, days: 200).map { Creepers.Spot(id: $0.id, frame: $0.frame.offsetBy(dx: 300 - $0.frame.minX, dy: 60), name: $0.name.offsetBy(dx: 300 - $0.frame.minX, dy: 60), days: $0.days, seed: $0.seed) }
        view.setCreepers(spots, scene: .jungle, style: .botanical)
        let all = try XCTUnwrap(view.layer?.sublayers?.first), one = try XCTUnwrap(all.sublayers?.first)
        XCTAssertLessThan(all.zPosition, 0, "behind what grows on the icons")
        view.setCreepers(spots, scene: .jungle, style: .botanical)
        XCTAssertTrue(all.sublayers?.first === one, "nothing changed, nothing drawn")
        view.setCreepers(spots, scene: .autumn, style: .botanical)
        XCTAssertFalse(view.layer?.sublayers?.first?.sublayers?.first === one)
        view.setCreepers([], scene: .autumn, style: .botanical)
        XCTAssertNil(view.layer?.sublayers?.first, "switched off, nothing is left")
    }

    func testNamesCanBeLargeOrBesideTheIcon() {
        let f = CGRect(x: 100, y: 100, width: 64, height: 64)
        XCTAssertGreaterThan(NameTag(size: 16).place("holiday.png", f).width, NameTag().place("holiday.png", f).width)
        XCTAssertGreaterThan(NameTag().place(Self.names[15], f).height, NameTag().place("cv", f).height, "two lines")
        XCTAssertGreaterThanOrEqual(NameTag(below: false).place("cv", f).minX, f.maxX)
    }

    /// To look at: KUDZU_VINES=/tmp/vines swift test --filter CreeperTests/testSamples
    func testSamples() throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_VINES"] else { throw XCTSkip("no KUDZU_VINES") }
        let kinds: [StandIn] = [.file(.folder), .file(.png), .file(.folder), .file(.plainText), .file(.plainText), .file(.plainText)]
        for (scene, style, n) in Scene.allCases.map({ ($0, ArtStyle.botanical, "") }) + [(.jungle, .paper, " paper"), (.jungle, .pixel, " pixel"), (.jungle, .botanical, " dropped")] {
            var spots = n == " dropped" ? Self.spots(18, dropped: 4) : Self.spots(15)
            for i in spots.indices { if let shape = kinds[i % 6].look()?.shape { spots[i].edges = shape.left...shape.right } }
            let icons = spots.enumerated().map { i, s in Postcard.Icon(what: kinds[i % 6], frame: s.frame, days: s.days.flatMap { $0 > 6 ? $0 : nil }, seed: s.seed) }
            let card = Postcard(size: Self.size, icons: icons, scene: scene, style: style, world: World(), effects: Effects.all.subtracting([.vines]), scenic: true)
            let k = 2.0, plain = try XCTUnwrap(card.image(pixelsPerPoint: k)), scale = Double(plain.width) / Self.size.width
            let b = try XCTUnwrap(Brush(width: Self.size.width, height: Self.size.height, scale: scale))
            b.draw(plain, x: 0, y: 0, width: Self.size.width, height: Self.size.height)
            for v in Creepers.grow(spots, in: Self.size) { CreeperPainter.image(v, scene: scene, style: style, scale: scale).map { b.draw($0, x: v.bounds.minX, y: v.bounds.minY, width: Double($0.width) / scale, height: Double($0.height) / scale) } }
            NSGraphicsContext.saveGraphicsState(); NSGraphicsContext.current = NSGraphicsContext(cgContext: b.ctx, flipped: true)
            let middle = NSMutableParagraphStyle(); middle.alignment = .center; middle.lineBreakMode = .byCharWrapping
            let shade = NSShadow(); shade.shadowColor = NSColor.black.withAlphaComponent(0.6); shade.shadowBlurRadius = 3; shade.shadowOffset = NSSize(width: 0, height: -1)
            for (i, s) in spots.enumerated() {
                NSAttributedString(string: Self.names[i % Self.names.count], attributes: [.font: NSFont.systemFont(ofSize: 12, weight: .medium), .foregroundColor: NSColor.white, .paragraphStyle: middle, .shadow: shade])
                    .draw(with: CGRect(x: s.frame.midX - 56, y: s.frame.maxY + 5, width: 112, height: 32), options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine])
            }
            NSGraphicsContext.restoreGraphicsState()
            try NSBitmapImageRep(cgImage: XCTUnwrap(b.image)).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(path)/\(scene)\(n).png"))
        }
    }
}
