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
        XCTAssertNil(desktop(.blocks, effects: Effects.all.subtracting([.monsters])).game)
        XCTAssertNil(desktop(.lawn, effects: Effects.all.subtracting([.zombies])).game)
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

    // MARK: Portal

    private func portal(_ width: Double = 1512, effects: Effects = Effects.all.subtracting([.roller, .drift]), light: World.Light = .day) throws -> (Backdrop, PortalWatch) {
        let b = Backdrop(.blocks, .botanical, size: CGSize(width: width, height: 900), floor: 60, pixelsPerPoint: 1, world: World(light: light), effects: effects)
        b.show([]) { $0 }
        return (b, try XCTUnwrap(b.game as? PortalWatch))
    }

    func testPortalLeavesNothingBehind() throws {
        let (b, game) = try portal()
        b.setMoving(true)
        let count = b.planted.sublayers?.count
        for act in ["grumble", "gulper", "stilts", "wander", "gift", "seenOff"] {
            let long = try XCTUnwrap(game.perform(act), act)
            XCTAssertGreaterThan(long, 3, act); XCTAssertLessThan(long, 25, act)
            XCTAssertNotNil(game.mob.animation(forKey: "ways"), act)
            game.halt()
            XCTAssertTrue(game.air.sublayers?.isEmpty ?? true, act)
            XCTAssertNil(game.mob.animationKeys(), act); XCTAssertEqual(game.mob.opacity, 0, act)
            XCTAssertEqual(b.planted.sublayers?.count, count, act)
        }
        b.setMoving(false)
        XCTAssertNil(game.swirl.animation(forKey: "turn"), "it keeps still too")
    }

    /// The light in the portal creeps, it doesn't flicker.
    func testSwirlIsSlow() throws {
        let (b, game) = try portal()
        b.setMoving(true)
        let a = try XCTUnwrap(game.swirl.animation(forKey: "turn") as? CAKeyframeAnimation)
        XCTAssertLessThanOrEqual(Double(a.values?.count ?? 0) / a.duration, 3)
        b.setMoving(false)
    }

    func testDispenserHasItsOwnSwitch() throws {
        let (one, with) = try portal(), (two, without) = try portal(effects: Effects.all.subtracting([.dispenser]))
        XCTAssertNotNil(with.dispenser); XCTAssertNil(without.dispenser)
        for _ in 0..<12 { without.halt(); XCTAssertNotNil(without.act(), "they still come out for a look") }
        XCTAssertNotNil(one.game); XCTAssertNotNil(two.game)
    }

    /// Whichever side the portal is on, the dispenser faces it from the middle of the desktop.
    func testDispenserKeepsItsDistance() throws {
        for width in [1100.0, 1512, 2560] { for light in [World.Light.day, .night] {
            let (b, game) = try portal(width, light: light), d = try XCTUnwrap(game.dispenser), door = try XCTUnwrap(b.props.first?.1)
            XCTAssertFalse(d.isHidden)
            XCTAssertGreaterThan(abs(d.position.x - door.position.x), 190, "\(width) \(light)")
            if let s = b.sleeper { XCTAssertGreaterThan(abs(d.position.x - s.position.x), 60, "\(width) not on the sleeping dog") }
        } }
    }

    func testStaysInWithoutRoom() throws {
        let (b, game) = try portal(260)
        XCTAssertNil(game.act()); XCTAssertEqual(game.dispenser?.isHidden, true); XCTAssertNotNil(b.game)
    }

    func testClickingThePortalCallsOne() throws {
        let (b, game) = try portal()
        let door = try XCTUnwrap(b.props.first?.1), p = pt(door.frame.minX + game.swirl.frame.midX, door.frame.minY + game.swirl.frame.midY)
        XCTAssertNotEqual(b.target(at: p), .game, "while nothing moves it's only a stone")
        b.setMoving(true)
        XCTAssertEqual(b.target(at: p), .game)
        XCTAssertNil(game.mob.animation(forKey: "ways"))
        b.press(at: p)
        XCTAssertNotNil(game.mob.animation(forKey: "ways"))
        b.setMoving(false)
    }

    func testDogComesWhenItsNeeded() throws {
        let (b, _) = try portal()
        b.setMoving(true)
        let dogs = try XCTUnwrap(b.residents), x = try XCTUnwrap(dogs.list.first?.x) - 120
        XCTAssertTrue(dogs.canChase(x))
        XCTAssertGreaterThan(try XCTUnwrap(dogs.chase(x)), 0)
        XCTAssertTrue(dogs.list.contains { abs($0.x - x) < 50 })
        b.setMoving(false)
        XCTAssertFalse(dogs.canChase(x))
    }

    /// Every monster looks different, and none is cut off.
    func testMonstersAreWhole() throws {
        for style in ArtStyle.allCases {
            var all = Set<Data>()
            for m in BlocksPainter.Monster.allCases { for s in BlocksPainter.Stride.allCases {
                let image = try XCTUnwrap(BlocksPainter.monster(m, s, style: style, scale: 1)), w = image.width, h = image.height, row = image.bytesPerRow
                let data = try XCTUnwrap(image.dataProvider?.data as Data?)
                all.insert(data)
                func solid(_ x: Int, _ y: Int) -> Bool { data[y * row + x * 4 + 3] > 40 }
                XCTAssertFalse((0..<w).contains { solid($0, 0) } || (0..<h).contains { solid(0, $0) || solid(w - 1, $0) }, "\(m) \(s) \(style)")
            } }
            XCTAssertEqual(all.count, 9, "\(style)")
        }
    }

    // MARK: Zombie Lawn

    private func lawn(_ width: Double = 1512, effects: Effects = Effects.all.subtracting([.roller, .drift]), light: World.Light = .day) throws -> (Backdrop, LawnWatch) {
        let b = Backdrop(.lawn, .botanical, size: CGSize(width: width, height: 900), floor: 60, pixelsPerPoint: 1, world: World(light: light), effects: effects)
        b.show([]) { $0 }
        return (b, try XCTUnwrap(b.game as? LawnWatch))
    }

    func testLawnLeavesNothingBehind() throws {
        let (b, game) = try lawn()
        b.setMoving(true)
        let count = b.planted.sublayers?.count
        for act in ["siege", "horde", "mow", "smell", "trip"] {
            let long = try XCTUnwrap(game.perform(act), act)
            XCTAssertGreaterThan(long, 5, act); XCTAssertLessThan(long, 25, act)
            XCTAssertNotNil(game.walkers[0].layer.animation(forKey: "ways"), act)
            game.halt()
            XCTAssertTrue(game.air.sublayers?.isEmpty ?? true, act)
            for w in game.walkers { XCTAssertNil(w.layer.animationKeys(), act); XCTAssertNil(w.body.animationKeys(), act); XCTAssertEqual(w.layer.opacity, 0, act) }
            for p in game.pieces { XCTAssertNil(p.animationKeys(), act) }
            XCTAssertEqual(b.planted.sublayers?.count, count, act)
        }
        b.setMoving(false)
    }

    /// Whatever the width, nobody walks past the plants, and everything of theirs has a place.
    func testLawnHoldsTheLine() throws {
        for width in [900.0, 1512, 2560] { for light in [World.Light.day, .night] {
            let (_, game) = try lawn(width, light: light)
            let line = try XCTUnwrap(game.shooters.last).position.x, dock = try XCTUnwrap(game.mower).position.x
            XCTAssertTrue(game.pieces.allSatisfy { !$0.isHidden }, "\(width) \(light)")
            for act in ["horde", "mow"] {
                _ = game.perform(act)
                for w in game.walkers { for p in w.part.ways.map(\.p) { XCTAssertGreaterThan((p.x - line) * (line - dock > 0 ? 1 : -1), 0, "\(act) \(width) \(light)") } }
            }
        } }
    }

    func testLawnSwitches() throws {
        let (one, bare) = try lawn(effects: Effects.all.subtracting([.sharpshooters, .mower]))
        XCTAssertTrue(bare.shooters.isEmpty); XCTAssertNil(bare.mower)
        for _ in 0..<12 { bare.halt(); XCTAssertNotNil(bare.act(), "they still come out") }
        XCTAssertNotNil(one.game)
    }

    func testLawnStaysQuietWithoutRoom() throws {
        let (b, game) = try lawn(260)
        XCTAssertNil(game.act()); XCTAssertTrue(game.pieces.allSatisfy(\.isHidden)); XCTAssertNotNil(b.game)
    }

    func testClickingAGraveCallsSomebody() throws {
        let (b, game) = try lawn(effects: Effects.all.subtracting([.residents, .roller, .drift, .relics]))
        b.setMoving(true)
        let g = try XCTUnwrap(game.graves.first), p = pt(g.position.x, g.position.y + 26)
        XCTAssertEqual(b.target(at: p), .game)
        b.press(at: p)
        XCTAssertNotNil(game.walkers[0].layer.animation(forKey: "ways"))
        b.setMoving(false)
        XCTAssertNil(game.walkers[0].layer.animation(forKey: "ways"))
    }

    func testClickingTheMowerSendsItOff() throws {
        let (b, game) = try lawn(effects: Effects.all.subtracting([.residents, .roller, .drift, .relics]))
        b.setMoving(true)
        let m = try XCTUnwrap(game.mower)
        b.press(at: pt(m.position.x, m.position.y + 16))
        XCTAssertNotNil(m.animation(forKey: "drive"))
        b.setMoving(false)
    }

    /// Every neighbour looks different in every pose, and none is cut off.
    func testNeighboursAreWhole() throws {
        for style in ArtStyle.allCases {
            var all = Set<Data>()
            for who in ZombiePainter.Neighbour.allCases { for p in ZombiePainter.Pose.allCases {
                let image = try XCTUnwrap(ZombiePainter.picture(who, p, style: style, scale: 1)), w = image.width, h = image.height, row = image.bytesPerRow
                let data = try XCTUnwrap(image.dataProvider?.data as Data?)
                all.insert(data)
                func solid(_ x: Int, _ y: Int) -> Bool { data[y * row + x * 4 + 3] > 40 }
                XCTAssertFalse((0..<w).contains { solid($0, 0) } || (0..<h).contains { solid(0, $0) || solid(w - 1, $0) }, "\(who) \(p) \(style)")
            } }
            XCTAssertEqual(all.count, 12, "\(style)")
        }
    }
}
