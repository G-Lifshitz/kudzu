import CoreGraphics
import Foundation

/// What someone has planted along the ground of one display, by scenery. Kept until picked.
final class Garden {
    struct Sprout: Equatable {
        /// Part of the screen's width, and points below the hill's surface.
        let x, down: Double
        let seed: UInt32
    }
    static let most = 40
    private let store: UserDefaults?, key: String
    private var all: [String: [[Double]]]
    /// What was last cleared, in case that was a mistake.
    private var cleared: [Scene: [Sprout]] = [:]
    /// What cleared files left behind. The same in every scenery.
    private(set) var relics: [Relic] { didSet { store?.set(relics.map(\.saved), forKey: relicKey) } }
    /// The ones that were taken away, until they're put back. Kept as well.
    private(set) var removedRelics: [Relic] { didSet { store?.set(removedRelics.map(\.saved), forKey: removedKey) } }
    private let relicKey: String, removedKey: String

    /// No store means it's forgotten on quitting. `before` is what an earlier version called the display.
    init(store: UserDefaults? = nil, display: String = "", before: String = "") {
        self.store = store; key = "garden \(display)"; relicKey = "relics \(display)"; removedKey = "removed relics \(display)"
        func saved(_ key: String) -> [Relic] { (store?.array(forKey: key) as? [[Double]] ?? []).compactMap(Relic.init(saved:)) }
        relics = saved(relicKey); removedRelics = saved(removedKey)
        all = (store?.dictionary(forKey: key) ?? store?.dictionary(forKey: "garden \(before)")) as? [String: [[Double]]] ?? [:]
    }

    func clear(_ scene: Scene) {
        guard !self[scene].isEmpty else { return }
        cleared[scene] = self[scene]; self[scene] = []
    }
    func canRestore(_ scene: Scene) -> Bool { self[scene].isEmpty && cleared[scene] != nil }
    func restore(_ scene: Scene) { if canRestore(scene) { self[scene] = cleared.removeValue(forKey: scene) ?? [] } }

    func add(_ relic: Relic) { add([relic]) }
    func add(_ new: [Relic]) { if !new.isEmpty { relics = Self.together(relics, new) } }
    func removeRelics() { if !relics.isEmpty { removedRelics = Self.together(removedRelics, relics); relics = [] } }
    var canRestoreRelics: Bool { !removedRelics.isEmpty }
    /// Next to whatever has been left since.
    func restoreRelics() { if canRestoreRelics { relics = Self.together(removedRelics, relics); removedRelics = [] } }
    private static func together(_ old: [Relic], _ new: [Relic]) -> [Relic] { new.reduce(old) { Relic.adding($1, to: $0) } }

    subscript(scene: Scene) -> [Sprout] {
        get {
            (all[scene.rawValue] ?? []).compactMap { v in
                guard v.count == 3, v.allSatisfy(\.isFinite), let seed = UInt32(exactly: v[2]) else { return nil }
                return Sprout(x: v[0], down: v[1], seed: seed)
            }
        }
        set {
            all[scene.rawValue] = newValue.suffix(Self.most).map { [$0.x, $0.down, Double($0.seed)] }
            store?.set(all, forKey: key)
        }
    }
}
