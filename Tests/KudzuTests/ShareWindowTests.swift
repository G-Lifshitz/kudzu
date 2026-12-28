import AppKit
import XCTest
@testable import Kudzu

final class ShareWindowTests: XCTestCase {
    func testCopiesAPictureThatFollowsTheSwitches() throws {
        let model = ShareModel([.init(name: "A", card: PostcardTests.card(), wallpaper: { nil })], caption: "Hello"), board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let tall = try XCTUnwrap(model.image).height
        model.hasCaption = false
        XCTAssertLessThan(try XCTUnwrap(model.image).height, tall)
        XCTAssertFalse(model.noWallpaper)
        model.hasWallpaper = true
        XCTAssertTrue(model.noWallpaper)
        XCTAssertNotNil(model.image)
        model.copy(to: board)
        XCTAssertNotNil(try XCTUnwrap(NSBitmapImageRep(data: XCTUnwrap(board.data(forType: .png)))))
    }

    @MainActor func testLetsGoOfThePictureWhenClosed() {
        weak var model: ShareModel?
        autoreleasepool {
            let m = ShareModel([.init(name: "A", card: PostcardTests.card(), wallpaper: { nil })], caption: "Hello"), window = ShareWindow(m)
            model = m
            window.close()
        }
        RunLoop.main.run(until: Date().addingTimeInterval(0.3))
        XCTAssertNil(model)
    }

    /// The window, to look at: KUDZU_POSTCARDS=/tmp/cards swift test --filter ShareWindowTests
    @MainActor func testWindowSample() throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_POSTCARDS"] else { throw XCTSkip("no KUDZU_POSTCARDS") }
        let d = ShareModel.Display(name: "Built-in Display", card: PostcardTests.card(caption: nil, size: CGSize(width: 1512, height: 945)), wallpaper: { nil })
        let model = ShareModel([d, d], caption: Postcard.caption(ages: [40, 0, 900])); model.hasWallpaper = true
        let window = ShareWindow(model); window.appearance = NSAppearance(named: .aqua)
        window.setFrameOrigin(NSPoint(x: -5000, y: -5000)); window.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(0.5))
        let shot = Process(); shot.executableURL = URL(fileURLWithPath: "/usr/sbin/screencapture"); shot.arguments = ["-x", "-o", "-l\(window.windowNumber)", "\(path)/window.png"]
        try shot.run(); shot.waitUntilExit()
        window.close()
    }
}
