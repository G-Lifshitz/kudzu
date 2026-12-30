import AppKit
import XCTest
@testable import Kudzu

final class RestTests: XCTestCase {
    private let screen = CGRect(x: 0, y: 0, width: 1512, height: 900)

    private func backdrop(_ scene: Scene, _ world: World = World()) -> Backdrop {
        let b = Backdrop(scene, .botanical, size: screen.size, floor: 60, pixelsPerPoint: 1, world: world)
        b.show([]) { $0 }
        b.setMoving(true)
        return b
    }
    private func wait(_ s: Double) { RunLoop.main.run(until: Date().addingTimeInterval(s)) }

    func testKnowsHowMuchShows() {
        let r = CGRect(x: 100, y: 100, width: 100, height: 100)
        func shown(_ w: [CGRect]) -> Double { Cover(windows: w).shows(r, of: screen) }
        XCTAssertEqual(shown([]), 1)
        XCTAssertEqual(shown([CGRect(x: 0, y: 0, width: 150, height: 900)]), 0.5)
        XCTAssertEqual(shown([CGRect(x: 0, y: 0, width: 150, height: 900), CGRect(x: 150, y: 0, width: 200, height: 900)]), 0, "two together")
        XCTAssertEqual(shown([CGRect(x: 125, y: 125, width: 50, height: 50)]), 0.75, "a hole in the middle")
        XCTAssertEqual(shown([CGRect(x: 0, y: 0, width: 150, height: 150), CGRect(x: 0, y: 0, width: 150, height: 150)]), 0.75, "counted once")
        XCTAssertEqual(Cover().shows(CGRect(x: 2000, y: 0, width: 10, height: 10), of: screen), 0, "off the screen")
    }

    func testAMaximisedWindowStopsWhateverIsBehindIt() {
        // The strip beside the Dock still shows. The menu bar counts as a window.
        let maximised = Cover(windows: [CGRect(x: 0, y: 60, width: 1512, height: 815), CGRect(x: 0, y: 875, width: 1512, height: 25)])
        for scene in Scene.allCases {
            for light in World.Light.allCases {
                let b = backdrop(scene, World(light: light))
                XCTAssertFalse(b.movers.contains(where: \.layer.isResting), "\(scene): nothing rests while it can be seen")
                b.rest(behind: maximised, napping: false)
                let awake = b.movers.filter { !$0.layer.isResting }
                XCTAssertTrue(awake.isEmpty, "\(scene) \(light): \(awake.count) of \(b.movers.count), \(awake.first?.trail.filter { b.shows($0) >= awake[0].least } ?? [])")
                b.rest(behind: Cover(), napping: false)
                XCTAssertFalse(b.movers.contains(where: \.layer.isResting), "\(scene) \(light)")
                b.setMoving(false)
            }
        }
    }

    /// Where they fall is up to chance, and some used to drift off the side and count as never seen.
    func testWhateverDriftsCanBeSeen() {
        for scene in [Scene.ocean, .snow, .autumn] {
            for _ in 0..<150 {
                let b = Backdrop(scene, .botanical, size: screen.size, floor: 60, pixelsPerPoint: 0.1, effects: [.hills, .drift])
                b.show([]) { $0 }; b.setMoving(true)
                XCTAssertFalse(b.movers.contains(where: \.layer.isResting), "\(scene)")
            }
        }
    }

    /// Only what's behind the window rests.
    func testHalfAScreenKeepsHalfOfItMoving() {
        let b = backdrop(.snow)
        b.rest(behind: Cover(windows: [CGRect(x: 0, y: 0, width: 756, height: 900)]), napping: false)
        for m in b.movers {
            let left = m.trail.allSatisfy { $0.maxX < 756 }, right = m.trail.contains { $0.minX > 756 }
            if left { XCTAssertTrue(m.layer.isResting) }
            if right { XCTAssertFalse(m.layer.isResting) }
        }
        XCTAssertTrue(b.movers.contains(where: \.layer.isResting)); XCTAssertTrue(b.movers.contains { !$0.layer.isResting })
    }

    /// Its own clock stands still, so it goes on from where it was.
    func testGoesOnFromWhereItStopped() {
        let l = CALayer()
        func now() -> Double { l.convertTime(CACurrentMediaTime(), from: nil) }
        l.rest(true)
        let then = now()
        wait(0.3)
        XCTAssertEqual(now(), then, accuracy: 0.001)
        l.rest(false)
        XCTAssertEqual(now(), then, accuracy: 0.02)
        wait(0.2)
        XCTAssertEqual(now(), then + 0.2, accuracy: 0.05)
        l.rest(true); l.rest(false)
        XCTAssertEqual(now(), then + 0.2, accuracy: 0.05, "again")
    }

    func testFadesInsteadOfHangingInTheAir() {
        let l = CALayer(); l.opacity = 0.6
        l.rest(true, fading: true)
        XCTAssertEqual(l.opacity, 0); XCTAssertEqual(l.speed, 1, "still moving while it fades")
        wait(1)
        XCTAssertEqual(l.speed, 0); XCTAssertTrue(l.isHidden)
        l.rest(false, fading: true)
        XCTAssertEqual(l.opacity, 0.6); XCTAssertEqual(l.speed, 1); XCTAssertFalse(l.isHidden)
        // Changing its mind halfway leaves it moving.
        l.rest(true, fading: true); l.rest(false, fading: true)
        wait(1)
        XCTAssertEqual(l.opacity, 0.6); XCTAssertEqual(l.speed, 1); XCTAssertFalse(l.isHidden)
    }

    func testAnimalsFinishWhatTheyDoAndThenSit() throws {
        Residents.restless = true
        defer { Residents.restless = false }
        let b = backdrop(.forest), r = try XCTUnwrap(b.residents)
        b.rest(behind: Cover(), napping: true)
        XCTAssertEqual(b.moving?.isResting, true)
        for _ in 0..<80 where !r.list.indices.allSatisfy(r.isIdle) { wait(0.1) }
        XCTAssertTrue(r.list.indices.allSatisfy(r.isIdle))
        XCTAssertTrue(r.list.allSatisfy { $0.act == .rest })
        b.rest(behind: Cover(), napping: false)
        XCTAssertFalse(r.list.indices.contains(where: r.isIdle)); XCTAssertEqual(b.moving?.isResting, false)
    }

    func testRestsOnlyAfterAWhileInAnotherApp() {
        var atDesktop = true, changes = 0
        let a = Attention(patience: 0.3) { atDesktop }
        a.onChange = { changes += 1 }
        a.look(); wait(0.5)
        XCTAssertFalse(a.isWorking)
        atDesktop = false; a.look()
        XCTAssertFalse(a.isWorking, "not at once")
        wait(0.5); XCTAssertTrue(a.isWorking)
        a.reached(); XCTAssertFalse(a.isWorking, "the pointer is on the ground")
        wait(0.5); XCTAssertTrue(a.isWorking, "and left it again")
        atDesktop = true; a.look(); XCTAssertFalse(a.isWorking)
        XCTAssertEqual(changes, 4)
    }

    func testOnlyFinderIsTheDesktop() {
        XCTAssertTrue(Attention.isDesktop("com.apple.finder"))
        XCTAssertFalse(Attention.isDesktop("com.apple.Safari")); XCTAssertFalse(Attention.isDesktop(nil), "a program without an id")
    }

    func testMotionIsRemembered() throws {
        let name = "app.kudzu.tests.motion", store = try XCTUnwrap(UserDefaults(suiteName: name))
        defer { store.removePersistentDomain(forName: name) }
        store.removePersistentDomain(forName: name)
        XCTAssertEqual(Settings(store: store).motion, .whenFree)
        for m in Motion.allCases { Settings(store: store).motion = m; XCTAssertEqual(Settings(store: store).motion, m) }
        XCTAssertEqual(Motion.allCases.map(\.rawValue), ["always", "whenFree", "never"], "saved, so they stay as they are")
    }
}
