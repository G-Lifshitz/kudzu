import AppKit
import XCTest
@testable import Kudzu

final class GameTests: XCTestCase {
    private func desktop(_ scene: Scene, width: Double = 1512, effects: Effects = Effects.all.subtracting([.residents, .roller, .drift]), style: ArtStyle = .botanical) -> Backdrop {
        let b = Backdrop(scene, style, size: CGSize(width: width, height: 900), floor: 60, pixelsPerPoint: 1, world: World(), effects: effects)
        b.show([]) { $0 }
        return b
    }

    private func wait(_ seconds: Double) { RunLoop.main.run(until: Date().addingTimeInterval(seconds)) }

    // MARK: The group

    func testAutomaticNeverPicksAGame() throws {
        for month in 1...12 {
            let day = try XCTUnwrap(Calendar.current.date(from: DateComponents(year: 2026, month: month, day: 15)))
            XCTAssertFalse(Scenery.seasonal.scene(on: day).isGame, "month \(month)")
        }
        for s in Scenery.allCases where s != .seasonal { XCTAssertEqual(Scenery.games.contains(s), s.scene().isGame, "\(s)") }
    }

    /// Only a Games scenery has a game, and only if it's switched on.
    func testOnlyWhereItBelongs() {
        for scene in Scene.allCases { XCTAssertEqual(desktop(scene).game != nil, scene.isGame, "\(scene)") }
        XCTAssertNil(desktop(.bombsite, effects: Effects.all.subtracting([.shootout])).game)
    }

    // MARK: Shootout

    private func shootout(_ width: Double = 1512, effects: Effects = Effects.all.subtracting([.residents, .roller, .drift])) throws -> (Backdrop, Shootout) {
        let b = desktop(.bombsite, width: width, effects: effects)
        return (b, try XCTUnwrap(b.game as? Shootout))
    }

    /// Slow at first, then faster, but never so fast that it flickers.
    func testLampNeverFlickers() {
        for long in [4.0, 9, 20] {
            let times = Shootout.blinks(for: long), gaps = zip(times.dropFirst(), times).map { $0 - $1 }
            XCTAssertGreaterThan(gaps.first ?? 0, 0.8)
            XCTAssertLessThan(gaps.last ?? 1, 0.5)
            for g in gaps { XCTAssertGreaterThanOrEqual(g, 1 / 3.0 - 1e-9) }
        }
        XCTAssertGreaterThan(Shootout.beat, 1 / 3.0, "nor do the shots")
    }

    func testBombIsRare() { for _ in 0..<50 { XCTAssertGreaterThanOrEqual(Shootout.untilNextBomb(), 180) } }

    /// Every scene ends, and nothing of it stays in the air.
    func testNothingIsLeftBehind() throws {
        let (b, game) = try shootout()
        let count = b.planted.sublayers?.count
        for act in ["exchange", "dash", "lookOut", "bomb"] {
            let long = try XCTUnwrap(game.perform(act))
            XCTAssertGreaterThan(long, 1); XCTAssertLessThan(long, 25, act)
            game.halt()
            XCTAssertTrue(game.air.sublayers?.isEmpty ?? true, act)
            XCTAssertEqual(b.planted.sublayers?.count, count, act)
            for f in game.fighters { XCTAssertNil(f.layer.animationKeys(), act); XCTAssertNil(f.body.animationKeys(), act) }
            XCTAssertEqual(game.bomb, .none)
        }
    }

    func testStopsWithTheDesktop() throws {
        let (b, game) = try shootout()
        b.setMoving(true); XCTAssertTrue(game.isMoving)
        _ = game.perform("exchange")
        b.setMoving(false)
        XCTAssertFalse(game.isMoving); XCTAssertTrue(game.air.sublayers?.isEmpty ?? true)
        let hot = Backdrop(.bombsite, .botanical, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: World(hot: true), effects: .all)
        hot.show([]) { $0 }; hot.setMoving(true)
        XCTAssertEqual(hot.game?.isMoving, false, "nobody fights in this heat")
    }

    func testStaysAwayWithoutRoom() throws {
        let (b, game) = try shootout(280)
        XCTAssertTrue(game.fighters.allSatisfy(\.layer.isHidden)); XCTAssertTrue(game.pieces.allSatisfy(\.isHidden))
        XCTAssertNil(game.act())
        XCTAssertNotNil(b.game)
    }

    /// They keep to their own part of the ground, clear of the walls and of icons.
    func testKeepsClearOfIcons() throws {
        let b = Backdrop(.bombsite, .botanical, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: World(), effects: Effects.all.subtracting([.residents]))
        let icon = CGRect(x: 640, y: 80, width: 64, height: 64)
        b.show([BackdropIcon(id: "a", frame: icon, shape: .stack)]) { $0 }
        let game = try XCTUnwrap(b.game)
        for p in game.pieces where !p.isHidden { XCTAssertFalse(p.frame.intersects(icon), "\(p.frame)") }
    }

    func testClickingTheBombPutsItOut() throws {
        let (b, game) = try shootout()
        b.setMoving(true)
        // As if its turn had come.
        game.bombIsDue(); game.go()
        // It takes a while to get there with it.
        let end = Date().addingTimeInterval(8)
        while game.bomb != .armed, Date() < end { wait(0.05) }
        XCTAssertEqual(game.bomb, .armed)
        let p = try XCTUnwrap(game.bombLayer).position
        XCTAssertEqual(b.target(at: p), .game)
        b.press(at: p)
        XCTAssertEqual(game.bomb, .none)
        XCTAssertTrue(game.air.sublayers?.isEmpty ?? true)
        b.setMoving(false)
    }

    func testClickingAFighterKnocksHimOut() throws {
        let (b, game) = try shootout()
        b.setMoving(true)
        let f = try XCTUnwrap(game.fighters.last), p = pt(f.layer.position.x, f.layer.position.y + 18)
        XCTAssertEqual(b.target(at: p), .game)
        b.press(at: p)
        XCTAssertTrue(f.out)
        b.setMoving(false)
    }

    func testBombHasItsOwnSwitch() throws {
        let (one, with) = try shootout(), (two, without) = try shootout(effects: Effects.all.subtracting([.bomb]))
        with.bombIsDue(); without.bombIsDue()
        XCTAssertEqual(with.pieces.count, without.pieces.count + 1, "the mark it goes on")
        for _ in 0..<12 { without.halt(); _ = without.act(); XCTAssertNil(without.bombLayer) }
        _ = with.act()
        XCTAssertNotNil(with.bombLayer)
        XCTAssertFalse(one === two)
    }
}
