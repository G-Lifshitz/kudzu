import AppKit
import UniformTypeIdentifiers
import XCTest
@testable import Kudzu

final class PostcardTests: XCTestCase {
    static func card(_ scene: Scene = .jungle, _ style: ArtStyle = .botanical, light: World.Light = .day, effects: Effects = .all, days: Int? = 130, caption: String? = nil, size: CGSize = CGSize(width: 1000, height: 640)) -> Postcard {
        let kinds: [StandIn] = [.file(.folder), .file(.pdf), .stack, .file(.png), .file(.application), .disk, .file(.plainText), .file(.zip)]
        let icons = kinds.enumerated().map { i, what in
            Postcard.Icon(what: what, frame: CGRect(x: size.width - 100 - Double(i / 4) * 110, y: 40 + Double(i % 4) * 118, width: 64, height: 64), days: what == .disk ? nil : days, seed: UInt32(30 + i))
        }
        var world = World(); world.light = light
        return Postcard(size: size, icons: icons, scene: scene, style: style, world: world, effects: effects, caption: caption)
    }

    private func pixels(_ image: CGImage?) throws -> Data {
        try XCTUnwrap(XCTUnwrap(image).dataProvider?.data) as Data
    }

    func testIsTheSizeOfTheScreenPlusTheCaption() throws {
        let plain = try XCTUnwrap(Self.card().image(pixelsPerPoint: 1)), signed = try XCTUnwrap(Self.card(caption: "Hello").image(pixelsPerPoint: 1))
        XCTAssertEqual(plain.width, 1000); XCTAssertEqual(plain.height, 640)
        XCTAssertEqual(signed.width, 1000); XCTAssertEqual(signed.height, 682)
    }

    func testStaysASensibleSizeOnABigScreen() throws {
        let big = try XCTUnwrap(Self.card(size: CGSize(width: 3008, height: 1692)).image())
        XCTAssertLessThanOrEqual(big.width, 2561)
    }

    func testShowsTheGrowthAndTheScenery() throws {
        let full = try pixels(Self.card().image(pixelsPerPoint: 1))
        XCTAssertNotEqual(full, try pixels(Self.card(days: nil).image(pixelsPerPoint: 1)))
        XCTAssertNotEqual(full, try pixels(Self.card(effects: Effects.all.subtracting([.growth])).image(pixelsPerPoint: 1)))
        XCTAssertNotEqual(full, try pixels(Self.card(effects: Effects.all.subtracting([.vines])).image(pixelsPerPoint: 1)))
        XCTAssertNotEqual(full, try pixels(Self.card(effects: Effects.all.subtracting([.hills])).image(pixelsPerPoint: 1)))
        XCTAssertNotEqual(full, try pixels(Self.card(light: .night).image(pixelsPerPoint: 1)))
    }

    func testWallpaperOnlyWhenAsked() throws {
        let red = try XCTUnwrap(Brush(size: 8, scale: 1)); red.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 8, height: 8), transform: nil), .hex(0xFF0000))
        var c = Self.card(effects: []); c.wallpaper = red.image
        let p = [UInt8](try pixels(c.image(pixelsPerPoint: 1)))
        XCTAssertEqual(Array(p[0..<3]), [255, 0, 0])
        c.wallpaper = nil
        XCTAssertNotEqual(Array([UInt8](try pixels(c.image(pixelsPerPoint: 1)))[0..<3]), [255, 0, 0])
    }

    func testEveryKindHasALook() {
        let odd = UTType(filenameExtension: "neverheardofit") ?? .data
        for what in [StandIn.stack, .disk, .file(.folder), .file(.data), .file(odd)] { XCTAssertNotNil(what.look(), "\(what)") }
    }

    func testCaption() {
        XCTAssertEqual(Postcard.caption(ages: []), "Not a single file on my desktop")
        XCTAssertEqual(Postcard.caption(ages: [0, 3]), "Nothing overgrown on my desktop")
        XCTAssertEqual(Postcard.caption(ages: [40]), "The only file on my desktop is overgrown. It's been ignored for 40 days.")
        XCTAssertEqual(Postcard.caption(ages: [40, 0]), "1 of 2 files on my desktop is overgrown. It's been ignored for 40 days.")
        XCTAssertEqual(Postcard.caption(ages: [40, 0, 400]), "2 of 3 files on my desktop are overgrown. The oldest has been ignored for over a year.")
        XCTAssertEqual(Postcard.caption(ages: [40, 900]), "2 of 2 files on my desktop are overgrown. The oldest has been ignored for 2 years.")
    }

    /// To look at: KUDZU_POSTCARDS=/tmp/cards swift test --filter PostcardTests
    func testSamples() throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_POSTCARDS"] else { throw XCTSkip("no KUDZU_POSTCARDS") }
        for (scene, style, light) in [(Scene.jungle, ArtStyle.botanical, World.Light.day), (.forest, .botanical, .night), (.ocean, .paper, .day), (.snow, .botanical, .dusk), (.autumn, .pixel, .day), (.desert, .botanical, .dawn)] {
            let start = Date(), image = try XCTUnwrap(Self.card(scene, style, light: light, caption: Postcard.caption(ages: [40, 0, 900]), size: CGSize(width: 1512, height: 945)).image())
            print("\(scene) took \(Date().timeIntervalSince(start)) s")
            try NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: "\(path)/\(scene).png"))
        }
    }
}
