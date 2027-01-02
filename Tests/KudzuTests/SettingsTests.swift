import SwiftUI
import XCTest
@testable import Kudzu

final class SettingsTests: XCTestCase {
    private func settings(_ name: String = #function) throws -> Kudzu.Settings {
        let suite = "app.kudzu.tests.settings." + name.filter(\.isLetter), store = try XCTUnwrap(UserDefaults(suiteName: suite))
        store.removePersistentDomain(forName: suite); addTeardownBlock { store.removePersistentDomain(forName: suite) }
        return Kudzu.Settings(store: store)
    }

    @MainActor func testTheWindowIsNamedAfterItsPage() throws {
        let window = SettingsWindow(settings: try settings())
        XCTAssertEqual(window.title, "Scenery")
        for p in SettingsWindow.Page.allCases { window.place.page = p; XCTAssertEqual(window.title, p.rawValue) }
        window.place.page = .energy
        XCTAssertFalse(window.meter.isRunning, "nobody is looking")
        XCTAssertEqual(window.frame.width, SettingsWindow.size.width); XCTAssertLessThanOrEqual(window.frame.height, SettingsWindow.size.height)
    }

    /// Nothing has to be scrolled to, whatever the scenery.
    @MainActor func testEveryPageFits() throws {
        let s = try settings()
        for scene in Scenery.allCases {
            s.scenery = scene
            func high(_ v: some View) -> Double { NSHostingController(rootView: VStack(alignment: .leading, spacing: 16) { v }.padding(SettingsView.edge).frame(width: SettingsView.wide + SettingsView.edge * 2)).sizeThatFits(in: CGSize(width: SettingsView.wide + SettingsView.edge * 2, height: .infinity)).height }
            let all = [high(SceneryPage(settings: s)), high(FilesPage(settings: s)), high(PlayPage(settings: s)), high(MacPage(settings: s)), high(EnergyPage(settings: s, meter: EnergyMeter())), high(GeneralPage(settings: s))]
            for (p, h) in zip(SettingsWindow.Page.allCases, all) { XCTAssertLessThanOrEqual(h, SettingsWindow.size.height, "\(p) in \(scene)"); XCTAssertGreaterThan(h, 100) }
        }
    }

    /// Whatever a part needs goes on with it, so that no click does nothing.
    func testTurningOnWhatItNeeds() {
        for e in Effect.byDay + Effect.byNight {
            var s = Switches(); Effect.allCases.forEach { s[$0] = false }
            s.turnOn(e)
            XCTAssertTrue(s.isOn(e), "\(e)"); XCTAssertTrue(s.also(e).isEmpty)
            XCTAssertTrue(Effect.allCases.filter { s[$0] }.allSatisfy { on in on == e || Switches(off: Set(Effect.allCases.map(\.rawValue))).also(e).contains(on) }, "nothing else")
        }
        XCTAssertEqual(Switches().also(.owl), [])
        for e in Effect.allCases { for n in e.needs { XCTAssertNotNil(Kudzu.Scene.allCases.compactMap { n.title(in: $0) }.first, "\(n) has no name to ask for") } }
    }

    func testReset() throws {
        let s = try settings()
        s.scenery = .ocean; s.style = .pixel; s.background = true; s.motion = .never; s.switches[.owl] = false
        s.reset()
        XCTAssertEqual(s.scenery, .jungle); XCTAssertEqual(s.style, .botanical); XCTAssertFalse(s.background); XCTAssertEqual(s.motion, .whenFree); XCTAssertEqual(s.switches, Switches())
    }

    func testTheMeterRemembersAMinute() {
        let m = EnergyMeter()
        m.start(every: 0.02); RunLoop.main.run(until: Date().addingTimeInterval(1.2))
        XCTAssertEqual(m.lately.count, 30); XCTAssertTrue(m.lately.allSatisfy { $0 >= 0 })
        m.stop(); XCTAssertTrue(m.lately.isEmpty)
    }

    func testSymbolsExist() {
        let all = SettingsWindow.Page.allCases.map(\.symbol) + ["leaf", "sparkles", "pawprint", "archivebox", "hand.tap", "fork.knife", "wind", "star", "snowflake", "cloud.snow", "hare", "arrow.up.forward", "sun.max", "battery.25", "thermometer", "internaldrive", "power", "gift", "arrow.counterclockwise", "play.fill", "moon.zzz.fill", "pause.fill", "bolt.fill", "checkmark", "plus"]
        for s in all { XCTAssertNotNil(NSImage(systemSymbolName: s, accessibilityDescription: nil), s) }
    }

    /// Every page to look at, without a window: KUDZU_SETTINGS=<folder> swift test --filter SettingsTests/testPictures
    @MainActor func testPictures() throws {
        guard let path = ProcessInfo.processInfo.environment["KUDZU_SETTINGS"] else { throw XCTSkip("no KUDZU_SETTINGS") }
        let s = try settings(), size = SettingsWindow.size
        for (scene, dark) in [(Scenery.allCases.last!, true), (.jungle, false)] {
            s.scenery = scene; s.background = dark; s.switches[.owl] = dark; s.switches[.run] = dark
            for page in SettingsWindow.Page.allCases {
                let meter = EnergyMeter(), place = SettingsWindow.Place(page)
                if page == .energy { meter.start(every: 0.1); RunLoop.main.run(until: Date().addingTimeInterval(1.5)) }
                let from = Date(), view = NSHostingView(rootView: SettingsView(settings: s, place: place, meter: meter))
                view.appearance = NSAppearance(named: dark ? .darkAqua : .aqua); view.frame = CGRect(origin: .zero, size: size); view.layoutSubtreeIfNeeded()
                print("PAGE \(page) in \(scene): \(Int(Date().timeIntervalSince(from) * 1000)) ms")
                RunLoop.main.run(until: Date().addingTimeInterval(0.3))
                let rep = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds)); view.cacheDisplay(in: view.bounds, to: rep)
                try XCTUnwrap(rep.representation(using: .png, properties: [:])).write(to: URL(fileURLWithPath: "\(path)/\(dark ? "dark" : "light")-\(page).png"))
                if page == .scenery { let t = Date(); s.switches[.hills].toggle(); view.layoutSubtreeIfNeeded(); RunLoop.main.run(until: Date().addingTimeInterval(0.01)); print("CLICK \(Int(Date().timeIntervalSince(t) * 1000)) ms"); s.switches[.hills].toggle() }
                meter.stop()
            }
        }
    }
}
