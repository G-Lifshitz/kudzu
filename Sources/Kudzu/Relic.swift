import CoreGraphics
import Foundation

/// What an overgrown file leaves on the ground once it has been dealt with. It knows
/// how old the file was, and nothing else about it.
struct Relic: Equatable {
    /// Part of the screen's width, and points below the hill's surface.
    let x, down: Double
    let days: Int
    let seed: UInt32

    /// The older the file, the grander the thing.
    enum Rank: Int, CaseIterable, Comparable {
        case cairn, standingStone, remains, gate
        init(days: Int) { self = days >= 365 ? .gate : days >= 90 ? .remains : days >= 30 ? .standingStone : .cairn }
        static func < (a: Rank, b: Rank) -> Bool { a.rawValue < b.rawValue }
    }
    var rank: Rank { Rank(days: days) }

    /// Said when it's clicked.
    var story: String { "Left by a file nobody touched for \(days) days" }

    /// How many fit on one display.
    static let most = 24

    /// When it's full, the plainest one makes room, and of those the one that's been there longest.
    static func adding(_ new: Relic, to list: [Relic]) -> [Relic] {
        var all = list + [new]
        while all.count > most, let least = all.map(\.rank).min(), let i = all.firstIndex(where: { $0.rank == least }) { all.remove(at: i) }
        return all
    }

    // Kept as plain numbers.
    var saved: [Double] { [x, down, Double(days), Double(seed)] }
    init(x: Double, down: Double, days: Int, seed: UInt32) { self.x = x; self.down = down; self.days = days; self.seed = seed }
    init?(saved v: [Double]) {
        guard v.count == 4, v.allSatisfy(\.isFinite), let days = Int(exactly: v[2]), let seed = UInt32(exactly: v[3]) else { return nil }
        self.init(x: v[0], down: v[1], days: days, seed: seed)
    }
}
