import SwiftUI
import XCTest
@testable import Kudzu

final class EnergyTests: XCTestCase {
    func testMeasuresOnlyWhileThePageIsOpen() throws {
        let m = EnergyMeter()
        XCTAssertFalse(m.isRunning)
        var open = true
        m.isWatched = { open }
        m.start(every: 0.1)
        RunLoop.main.run(until: Date().addingTimeInterval(0.4))
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(m.processor), 0)
        XCTAssertGreaterThan(try XCTUnwrap(m.memory), 1)
        open = false
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertFalse(m.isRunning, "stops by itself")
        XCTAssertNil(m.processor, "and shows nothing old next time")
    }

    /// Seconds of work come out as seconds, whatever this Mac counts in.
    func testCountsProcessorTimeCorrectly() throws {
        let from = try XCTUnwrap(EnergyMeter.usage()).seconds, start = clock()
        while Double(clock() - start) / Double(CLOCKS_PER_SEC) < 0.3 {}
        XCTAssertEqual(try XCTUnwrap(EnergyMeter.usage()).seconds - from, 0.3, accuracy: 0.05)
    }

    func testListsWhatMovesInEachScenery() {
        for scene in Scene.allCases {
            let list = DrawingCost.list(in: scene).map(\.effect)
            for e in [Effect.drift, .butterflies, .fish, .roller, .residents, .fireflies, .owl] { XCTAssertEqual(list.contains(e), e.name(in: scene) != nil, "\(e) in \(scene)") }
            for e in list { XCTAssertFalse(EnergyPage.name(e, scene).isEmpty) }
        }
    }
}
