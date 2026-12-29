import AppKit
import XCTest
@testable import Kudzu

final class RelicTests: XCTestCase {
    private func file(_ name: String, _ days: Int, touched: Double? = nil) -> DesktopFile {
        DesktopFile(name: name, type: .text, isScreenshot: false, lastTouched: Date(timeIntervalSinceReferenceDate: touched ?? Double(name.count * 1000 + days)), daysIgnored: days)
    }
    private func all(_ f: DesktopFile...) -> [String: DesktopFile] { Dictionary(uniqueKeysWithValues: f.map { ($0.name, $0) }) }

    func testOnlyOvergrownFilesThatAreDealtWithCount() {
        let before = all(file("gone", 200), file("opened", 60), file("kept", 90), file("new and gone", 2), file("old name", 45, touched: 5))
        let now = all(file("opened", 0), file("kept", 91), file("another name", 45, touched: 5))
        XCTAssertEqual(DesktopFile.dealtWith(before: before, now: now), ["gone", "opened"])
        XCTAssertEqual(DesktopFile.dealtWith(before: before, now: [:]), ["gone", "opened", "kept", "old name"])
        XCTAssertEqual(DesktopFile.dealtWith(before: [:], now: now), [])
        // One new name can't excuse two files.
        XCTAssertEqual(DesktopFile.dealtWith(before: all(file("a", 45, touched: 5), file("b", 45, touched: 5)), now: all(file("c", 45, touched: 5))).count, 1)
    }

    /// Leaving "All Files Old" while a check is still under way.
    func testMadeUpAgesAreNotDealtWith() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString), name = "app.kudzu.tests.madeup"
        let store = try XCTUnwrap(UserDefaults(suiteName: name))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: folder); store.removePersistentDomain(forName: name) }
        for f in ["a", "b", "c", "d"] { try Data().write(to: folder.appendingPathComponent(f)) }
        let scanner = DesktopScanner(folder: folder, defaults: store)
        scanner.demoAges = true
        let pretend = try XCTUnwrap(scanner.scan())
        XCTAssertTrue(pretend.values.allSatisfy { $0.madeUp && $0.stage > .fresh })
        scanner.demoAges = false
        let real = try XCTUnwrap(scanner.scan())
        XCTAssertTrue(real.values.allSatisfy { !$0.madeUp && $0.stage == .fresh })
        XCTAssertEqual(DesktopFile.dealtWith(before: pretend, now: real), [])
        // A file that's really gone still flowers, but its age is no reason for a relic.
        try FileManager.default.removeItem(at: folder.appendingPathComponent("a"))
        XCTAssertEqual(DesktopFile.dealtWith(before: pretend, now: try XCTUnwrap(scanner.scan())), ["a"])
        XCTAssertEqual(pretend["a"]?.madeUp, true)
    }

    func testOlderFilesLeaveGranderThings() {
        XCTAssertEqual([7, 29, 30, 89, 90, 364, 365, 4000].map { Relic.Rank(days: $0) }, [.cairn, .cairn, .standingStone, .standingStone, .remains, .remains, .gate, .gate])
        func relic(_ days: Int, _ seed: UInt32) -> Relic { Relic(x: 0.5, down: 0, days: days, seed: seed) }
        var list: [Relic] = []
        for i in 0..<40 { list = Relic.adding(relic(i % 4 == 0 ? 400 : 10, UInt32(i)), to: list) }
        XCTAssertEqual(list.count, Relic.most); XCTAssertEqual(list.filter { $0.rank == .gate }.count, 10, "the best ones stay")
        XCTAssertEqual(list.last?.seed, 39)
        XCTAssertEqual(list.compactMap { Relic(saved: $0.saved) }, list); XCTAssertNil(Relic(saved: [1, 2])); XCTAssertNil(Relic(saved: [0, 0, 1.5, 3]))
    }

    private func ground(_ garden: Garden, _ scene: Scene = .forest, icons: [CGRect] = [], effects: Effects = .all) -> Backdrop {
        let b = Backdrop(scene, .botanical, size: CGSize(width: 1200, height: 700), floor: 40, pixelsPerPoint: 1, garden: garden, effects: effects)
        b.show(icons.enumerated().map { BackdropIcon(id: "\($0)", frame: $1, shape: .stack) }) { $0 }
        return b
    }

    func testTheyStandNearWhereTheFileWasAndStay() throws {
        let name = "app.kudzu.tests.relics", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        let b = ground(Garden(store: store, display: "a"))
        for _ in 0..<8 { b.leave(days: 100, near: 500) }
        let xs = b.relics.map { $0.0.x * 1200 }.sorted()
        XCTAssertEqual(xs.count, 8); XCTAssertLessThan(abs(b.relics[0].0.x * 1200 - 500), 70)
        for (a, c) in zip(xs, xs.dropFirst()) { XCTAssertGreaterThanOrEqual(c - a, 77, "none in front of another") }
        // Still there after a restart, in any scenery, on that display only.
        XCTAssertEqual(ground(Garden(store: store, display: "a"), .ocean).relics.map(\.0), b.relics.map(\.0))
        XCTAssertTrue(ground(Garden(store: store, display: "b")).relics.isEmpty)
        for _ in 0..<40 { b.leave(days: 400, near: 500) }
        XCTAssertEqual(b.relics.count, Relic.most); XCTAssertTrue(b.relics.allSatisfy { $0.0.rank == .gate })
    }

    func testOnlyNewOnesRise() {
        let g = Garden()
        for i in 0..<Relic.most { g.add(Relic(x: 0.04 * Double(i), down: 0, days: 100, seed: UInt32(i + 1))) }
        let b = ground(g), was = g.relics
        func rising() -> Int { b.relics.filter { $0.1.animation(forKey: "rise") != nil }.count }
        b.leave(days: 8, near: 500)
        XCTAssertEqual(g.relics, was, "no room for a plain one"); XCTAssertEqual(rising(), 0)
        b.leave(days: 400, near: 500)
        XCTAssertEqual(g.relics.last?.days, 400); XCTAssertEqual(rising(), b.calm ? 0 : 1)
    }

    /// A big clean-up: 300 files at once.
    func testOnlyTheOnesThatStayAreDrawn() {
        let g = Garden(), first = Relic(x: 0.3, down: 0, days: 500, seed: 1), plain = Relic(x: 0.6, down: 0, days: 9, seed: 2)
        g.add([first, plain])
        let b = ground(g)
        var files: [(days: Int, x: Double, seed: UInt32)] = []
        for i in 0..<300 { files.append((7 + i, Double(i % 12) * 100, UInt32(i + 10))) }
        b.leave(files)
        XCTAssertEqual(g.relics.count, Relic.most); XCTAssertEqual(b.relics.map(\.0), g.relics)
        XCTAssertEqual(g.relics.first, first); XCTAssertFalse(g.relics.contains(plain))
        let days: [Int] = g.relics.dropFirst().map { $0.days }
        XCTAssertEqual(days, Array(307 - (Relic.most - 1)..<307), "the oldest files' stay")
        // Nowhere to stand: nothing changes.
        let row: [CGRect] = (0..<20).map { CGRect(x: Double($0) * 64, y: 44, width: 64, height: 64) }
        let was = g.relics, full = ground(g, icons: row)
        XCTAssertTrue(full.spans().isEmpty); full.leave(files); XCTAssertEqual(g.relics, was)
    }

    func testClickingOneTellsAndTakesNothing() throws {
        let b = ground(Garden()), words = b.front.sublayers?.count ?? 0
        b.leave(days: 203, near: 300)
        let f = try XCTUnwrap(b.relics.first).1.frame
        let p = try XCTUnwrap(stride(from: f.minY + 12, to: f.maxY, by: 3).map { pt(f.midX, $0) }.first { b.target(at: $0) == .relic(0) })
        XCTAssertFalse(b.press(at: p)); XCTAssertEqual(b.relics.count, 1)
        XCTAssertGreaterThan(b.front.sublayers?.count ?? 0, words)
        XCTAssertEqual(b.relics[0].0.story, "Left by a file nobody touched for 203 days")
        // Switched off, there's nothing to see, nothing to click and nothing new.
        let off = ground(b.garden, effects: Effects.all.subtracting([.relics]))
        off.leave(days: 50, near: 700)
        XCTAssertTrue(off.relics.isEmpty); XCTAssertEqual(off.garden.relics.count, 1); XCTAssertNotEqual(off.target(at: p), .relic(0))
    }

    func testIconsGoFirst() {
        let g = Garden(), b = ground(g)
        b.leave(days: 40, near: 600)
        let icon = CGRect(x: 568, y: 60, width: 64, height: 64), covered = ground(g, icons: [icon])
        XCTAssertTrue(covered.relics[0].1.isHidden)
        covered.leave(days: 40, near: 600)
        XCTAssertFalse(covered.relics[1].1.isHidden, "a new one finds room beside it")
        XCTAssertNil(Backdrop.spot(near: 5, in: [], taken: []))
        XCTAssertEqual(Backdrop.spot(near: 100, in: [0...800], taken: [], behind: [100]), 40, "not in front of a tree")
        XCTAssertEqual(Backdrop.spot(near: 100, in: [80...120], taken: [], behind: [100]), 96, "unless there's nowhere else")
    }

    func testRemovedOnesCanComeBack() {
        let g = Garden(); g.add(Relic(x: 0.5, down: 1, days: 40, seed: 3)); let was = g.relics
        XCTAssertFalse(g.canRestoreRelics)
        g.removeRelics(); g.removeRelics(); XCTAssertTrue(g.relics.isEmpty); XCTAssertTrue(g.canRestoreRelics)
        g.restoreRelics(); XCTAssertEqual(g.relics, was); XCTAssertFalse(g.canRestoreRelics)
    }

    func testRemovedOnesCanComeBackLater() throws {
        let name = "app.kudzu.tests.removed", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        func again() -> Garden { Garden(store: store, display: "a") }
        // Saved by a version that didn't keep removed ones.
        let old = [Relic(x: 0.5, down: 1, days: 40, seed: 3), Relic(x: 0.2, down: 4, days: 400, seed: 8)]
        store.set(old.map(\.saved), forKey: "relics a")
        XCTAssertEqual(again().relics, old); XCTAssertFalse(again().canRestoreRelics)

        // Quitting, or a display that comes and goes: both read it from the start again.
        again().removeRelics()
        XCTAssertTrue(again().relics.isEmpty); XCTAssertTrue(again().canRestoreRelics)
        XCTAssertFalse(Garden(store: store, display: "b").canRestoreRelics)

        // Another file leaves one, and not where the others will be.
        let b = ground(again())
        b.leave(days: 100, near: 600)
        let new = try XCTUnwrap(b.garden.relics.first)
        XCTAssertGreaterThanOrEqual(abs(new.x * 1200 - 600), 60)
        XCTAssertTrue(again().canRestoreRelics)
        again().restoreRelics()
        XCTAssertEqual(again().relics, old + [new]); XCTAssertFalse(again().canRestoreRelics)

        // Removing twice forgets neither.
        let g = again(), extra = Relic(x: 0.8, down: 0, days: 9, seed: 5)
        g.removeRelics(); g.add(extra); g.removeRelics()
        XCTAssertEqual(again().removedRelics, old + [new, extra])
        for i in 0..<30 { g.add(Relic(x: 0.1, down: 0, days: 100, seed: UInt32(i + 100))) }
        g.restoreRelics()
        XCTAssertEqual(g.relics.count, Relic.most); XCTAssertEqual(g.relics.filter { $0.rank == .gate }.count, 1, "the best ones stay")
    }

    func testTheJournalKeepsCount() throws {
        let name = "app.kudzu.tests.cleared", store = try XCTUnwrap(UserDefaults(suiteName: name))
        store.removePersistentDomain(forName: name)
        defer { store.removePersistentDomain(forName: name) }
        let j = Journal(store: store); j.clear(days: [40]); j.clear(days: [300, 9])
        XCTAssertEqual(Journal(store: store).cleared, 3); XCTAssertEqual(Journal(store: store).oldest, 300)
    }

    /// A whole display with everything on it.
    func testScenes() throws {
        guard let folder = ProcessInfo.processInfo.environment["KUDZU_RELICS"] else { throw XCTSkip("only when asked") }
        for scene in Scene.allCases {
            let g = Garden(), b = ground(g, scene)
            for (i, days) in [400, 12, 120, 45, 20, 200, 60].enumerated() { b.leave(days: days, near: 80 + Double(i) * 165, seed: UInt32(i * 13 + 5)) }
            let card = Postcard(size: CGSize(width: 1200, height: 420), icons: [], scene: scene, style: .botanical, world: World(), effects: .all, garden: g)
            let data = try XCTUnwrap(card.image(pixelsPerPoint: 1).flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) })
            try data.write(to: URL(fileURLWithPath: folder).appendingPathComponent("scene-\(scene.rawValue).png"))
        }
    }

    /// KUDZU_RELICS=folder swift test --filter RelicTests/testSheet
    func testSheet() throws {
        guard let folder = ProcessInfo.processInfo.environment["KUDZU_RELICS"] else { throw XCTSkip("only when asked") }
        for style in ArtStyle.allCases {
            let w = RelicPainter.size.width, h = RelicPainter.size.height, b = try XCTUnwrap(Brush(width: w * 8, height: h * 4, scale: 2))
            b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: w * 8, height: h * 4), transform: nil), .hex(0x9DB7C4))
            for (x, scene) in Scene.allCases.enumerated() {
                for rank in Relic.Rank.allCases {
                    try b.draw(XCTUnwrap(RelicPainter.picture(rank, scene, seed: UInt32(x * 7 + 1), style: style, scale: 2)), x: Double(x) * w, y: Double(rank.rawValue) * h, width: w, height: h)
                }
            }
            let data = try XCTUnwrap(b.image.flatMap { NSBitmapImageRep(cgImage: $0).representation(using: .png, properties: [:]) })
            try data.write(to: URL(fileURLWithPath: folder).appendingPathComponent("relics-\(style.rawValue).png"))
        }
    }
}
