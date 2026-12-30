import AppKit
import XCTest
@testable import Kudzu

final class PaceTests: XCTestCase {
    /// macOS puts the desktop together again for every step of these, so none may run at full speed.
    func testWhatNeverStopsIsRedrawnSlowly() {
        func endless(_ l: CALayer) -> [(String, CAAnimation)] {
            (l.animationKeys() ?? []).compactMap { k in l.animation(forKey: k).map { (k, $0) } }.filter { $0.1.repeatCount == .infinity } + (l.sublayers ?? []).flatMap(endless)
        }
        for scene in [Scene.jungle, .forest, .desert, .snow, .ocean, .spring, .summer, .autumn] {
            var count = 0
            for light in World.Light.allCases {
                let b = Backdrop(scene, .botanical, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: World(light: light))
                b.show([]) { $0 }
                b.setMoving(true)
                for (key, a) in endless(b.back) + endless(b.front) {
                    count += 1
                    XCTAssertTrue((1...Float(Pace.calm)).contains(a.preferredFrameRateRange.maximum), "\(key) in \(scene) at \(light)")
                }
                b.setMoving(false)
            }
            XCTAssertGreaterThan(count, 0, "\(scene)")
        }
    }

    /// They walk about all day, so that counts too.
    func testAnimalsWalkSlowlyEnough() throws {
        let b = Backdrop(.forest, .botanical, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1)
        b.show([]) { $0 }
        b.setMoving(true)
        let animals = try XCTUnwrap(b.residents)
        // Core Animation drops what's not on screen at the end of a transaction, so this one stays open.
        CATransaction.begin()
        defer { CATransaction.commit() }
        animals.drop(from: pt(animals.list[0].x + 200, 200))
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        let walk = animals.list.compactMap { $0.layer.animation(forKey: "walk") }.first
        XCTAssertEqual(try XCTUnwrap(walk).preferredFrameRateRange.maximum, Float(Pace.calm))
    }

    /// Seldom enough to be cheap, often enough that nothing visibly jumps from one place to the next.
    func testNothingFloatsInLargeSteps() throws {
        var fastest = 0.0
        for scene in Scene.allCases {
            for light in [World.Light.day, .night] {
                let b = Backdrop(scene, .botanical, size: CGSize(width: 1512, height: 900), floor: 60, pixelsPerPoint: 1, world: World(light: light))
                b.show([]) { $0 }
                b.setMoving(true)
                XCTAssertFalse(b.moving?.sublayers?.contains { $0 is CAEmitterLayer } ?? false, "nothing slows those down")
                for m in b.movers {
                    guard let a = m.layer.animation(forKey: "path") as? CAKeyframeAnimation, let path = a.path else { continue }
                    var at = CGPoint.zero, long = 0.0
                    path.applyWithBlock { e in
                        let p = e.pointee.points[0]
                        if e.pointee.type == .addLineToPoint { long += hypot(p.x - at.x, p.y - at.y) }
                        at = p
                    }
                    let step = long / a.duration / Double(a.preferredFrameRateRange.maximum)
                    fastest = max(fastest, step)
                    XCTAssertLessThan(step, 4, "\(scene)")
                }
                b.setMoving(false)
            }
        }
        print("The fastest moves \(fastest) points at a time.")
        XCTAssertGreaterThan(fastest, 1)
    }
}
