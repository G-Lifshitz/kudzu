import AppKit

/// Vines from one old file to the next. They go around every name, and where there's no way
/// around, none grows. Everything here is measured from the top left of one display.
enum Creepers {
    /// An icon, and where its name is.
    struct Spot: Equatable {
        let id: String
        let frame: CGRect, name: CGRect
        /// nil if nothing grows there. It's still in the way.
        let days: Int?
        let seed: UInt32
        /// From where to where the icon itself goes, out of 64. A page is narrower than a folder.
        var edges = 0.0...64
        var zoom: Double { frame.width / 64 }
    }
    struct Leaf: Equatable { let at: Double, foot: CGPoint, angle, length, tone: Double, kind: Int }
    struct Vine: Equatable {
        let id: String
        /// From the older file. As far as it has grown, that is.
        let path: [CGPoint]
        let leaves: [Leaf]
        let zoom: Double, seed: UInt32
        /// With room for the leaves and a shadow.
        var bounds: CGRect {
            let x = path.map(\.x), y = path.map(\.y), pad = 18 * zoom
            return CGRect(x: x.min()!, y: y.min()!, width: x.max()! - x.min()!, height: y.max()! - y.min()!).insetBy(dx: -pad, dy: -pad).integral
        }
    }

    /// Both files have to be this old.
    static let youngest = 30
    /// How far a vine has got after so many days, 0 to 1.
    static func grown(_ days: Int) -> Double { days < youngest ? 0 : 0.45 + 0.55 * clamp(Double(days - youngest) / 30) }

    private struct Link { let a, b: Int, way: [CGPoint], long: Double }

    static func grow(_ spots: [Spot], in size: CGSize) -> [Vine] {
        let old = spots.indices.filter { (spots[$0].days ?? 0) >= youngest }.sorted { spots[$0].id < spots[$1].id }
        var links: [Link] = []
        for (n, i) in old.enumerated() {
            for j in old.dropFirst(n + 1) {
                let a = spots[i], b = spots[j]
                guard hypot(a.frame.midX - b.frame.midX, a.frame.midY - b.frame.midY) < 190 * max(a.zoom, b.zoom) else { continue }
                let older = a.days! >= b.days!, from = older ? i : j, to = older ? j : i
                if let way = route(from, to, spots, size) { links.append(Link(a: from, b: to, way: way, long: length(way))) }
            }
        }
        links.sort { ($0.long, spots[$0.a].id, spots[$0.b].id) < ($1.long, spots[$1.a].id, spots[$1.b].id) }
        // Enough to join everything up, and a few more. Never a tangle.
        var group = Array(spots.indices), many = [Int](repeating: 0, count: spots.count), vines: [Vine] = []
        func top(_ i: Int) -> Int { var i = i; while group[i] != i { i = group[i] }; return i }
        for l in links {
            let seed = spots[l.a].seed ^ (spots[l.b].seed &* 31)
            var r = SeededRandom(seed)
            let joins = top(l.a) != top(l.b)
            guard many[l.a] < 3, many[l.b] < 3, joins || r.chance(0.3) else { continue }
            group[top(l.a)] = top(l.b); many[l.a] += 1; many[l.b] += 1
            vines.append(vine(l, spots, seed))
        }
        return vines
    }

    // MARK: The way there

    /// The shortest curve from one icon's side to the other's that nothing is in the way of.
    private static func route(_ i: Int, _ j: Int, _ spots: [Spot], _ size: CGSize) -> [CGPoint]? {
        let a = spots[i], b = spots[j], zoom = max(a.zoom, b.zoom)
        let around = a.frame.union(b.frame).insetBy(dx: -80 * zoom, dy: -60 * zoom)
        let near = spots.indices.filter { spots[$0].frame.union(spots[$0].name).intersects(around) }
        let names = near.map { spots[$0].name.insetBy(dx: -5, dy: -5) }
        let others = near.filter { $0 != i && $0 != j }.map { spots[$0].frame.insetBy(dx: -2, dy: -2) }
        // Halfway it's nobody's any more, not even in front of its own icons.
        let own = [a.frame, b.frame].map { $0.insetBy(dx: 7 * zoom, dy: 7 * zoom) }
        let screen = CGRect(origin: .zero, size: size).insetBy(dx: 8, dy: 8)
        var r = SeededRandom(a.seed &+ b.seed)
        let wave = r.next(2, 3.4) * zoom, turns = r.pick([1.5, 2, 2.5]) * .pi, phase = r.next(0, 6)
        var best: ([CGPoint], Double)?
        for from in feet(a) { for to in feet(b) { for deep in [16.0, 32, 50, 68] {
            let d = deep * zoom, sag = from.side == to.side ? 0 : 16 * zoom
            let p = [from.at, pt(from.at.x + from.side * d, from.at.y + sag), pt(to.at.x + to.side * d, to.at.y + sag), to.at]
            let steps = 32
            let way = (0...steps).map { n -> CGPoint in
                let t = Double(n) / Double(steps), at = Plant.Vine.bezier(p, t), next = Plant.Vine.bezier(p, min(1, t + 0.01)), last = Plant.Vine.bezier(p, max(0, t - 0.01))
                let dx = next.x - last.x, dy = next.y - last.y, far = max(0.001, hypot(dx, dy)), off = sin(t * turns + phase) * wave * sin(t * .pi)
                return pt(at.x - dy / far * off, at.y + dx / far * off)
            }
            let long = length(way)
            if let best, best.1 <= long { continue }
            let clear = way.enumerated().allSatisfy { n, q in
                screen.contains(q) && !names.contains { $0.contains(q) } && !others.contains { $0.contains(q) } && (n < 4 || n > steps - 4 || !own.contains { $0.contains(q) })
            }
            if clear { best = (way, long) }
        } } }
        return best?.0
    }

    /// Where a vine can take root: low and halfway up on both sides.
    private static func feet(_ s: Spot) -> [(at: CGPoint, side: Double)] {
        [-1.0, 1].flatMap { side in [0.42, 0.8].map { (pt(s.frame.minX + (side < 0 ? s.edges.lowerBound + 4 : s.edges.upperBound - 4) * s.zoom, s.frame.minY + s.frame.height * $0), side) } }
    }

    private static func length(_ p: [CGPoint]) -> Double { zip(p, p.dropFirst()).reduce(0) { $0 + hypot($1.1.x - $1.0.x, $1.1.y - $1.0.y) } }

    private static func vine(_ l: Link, _ spots: [Spot], _ seed: UInt32) -> Vine {
        let a = spots[l.a], b = spots[l.b], zoom = max(a.zoom, b.zoom), far = grown(min(a.days!, b.days!))
        let path = Array(l.way.prefix(max(4, Int((Double(l.way.count) * far).rounded()))))
        let names = spots.map { $0.name.insetBy(dx: -2, dy: -2) }.filter { $0.intersects(a.frame.union(b.frame).insetBy(dx: -90 * zoom, dy: -90 * zoom)) }
        var r = SeededRandom(seed &+ 1), leaves: [Leaf] = []
        let many = max(3, Int(length(path) / (8.5 * zoom)))
        for n in 0..<many {
            let t = (Double(n) + r.next(0.25, 0.75)) / Double(many), k = t * Double(path.count - 1), i = min(path.count - 2, Int(k)), q = k - Double(i)
            let foot = pt(path[i].x + (path[i + 1].x - path[i].x) * q, path[i].y + (path[i + 1].y - path[i].y) * q)
            let along = atan2(path[i + 1].y - path[i].y, path[i + 1].x - path[i].x), turn = r.next(0.65, 1.25), size = r.next(7.5, 11) * zoom * (far < 1 ? 1 - t * 0.45 : 1), tone = r.next()
            let kind = r.chance(0.16) ? 2 : r.chance(0.35) ? 1 : 0, side: Double = n % 2 == 0 ? 1 : -1
            // The other way round if it would touch a name, or smaller, or not at all.
            for (s, long) in [(side, size), (-side, size), (side, size * 0.55), (-side, size * 0.55)] {
                let leaf = Leaf(at: t, foot: foot, angle: along + s * turn, length: long, tone: tone, kind: kind)
                if !names.contains(where: { $0.intersects(box(leaf)) }) { leaves.append(leaf); break }
            }
        }
        return Vine(id: "\(a.id) \(b.id)", path: path, leaves: leaves, zoom: zoom, seed: seed)
    }

    /// Everything a leaf, or whatever is there instead, can cover.
    static func box(_ l: Leaf) -> CGRect {
        let n = l.length * 1.12, tip = pt(l.foot.x + cos(l.angle) * n, l.foot.y + sin(l.angle) * n), wide = n * 0.4
        return CGRect(x: min(l.foot.x, tip.x), y: min(l.foot.y, tip.y), width: abs(tip.x - l.foot.x), height: abs(tip.y - l.foot.y)).insetBy(dx: -wide, dy: -wide)
    }
}

/// How Finder writes the names on the desktop.
struct NameTag: Equatable {
    var size = 12.0, below = true, info = false

    static var finder: NameTag {
        let all = CFPreferencesCopyAppValue("DesktopViewSettings" as CFString, "com.apple.finder" as CFString) as? [String: Any], v = all?["IconViewSettings"] as? [String: Any]
        return NameTag(size: clamp((v?["textSize"] as? NSNumber)?.doubleValue ?? 12, 8, 24), below: (v?["labelOnBottom"] as? NSNumber)?.boolValue ?? true, info: (v?["showItemInfo"] as? NSNumber)?.boolValue ?? false)
    }

    /// Where the name of an icon can be. Rather too large than too small: Finder doesn't say
    /// where it breaks a line. No name means any name.
    func place(_ name: String?, _ icon: CGRect) -> CGRect {
        let line = size * 1.35, most = max(112, icon.width + 48) * max(1, size / 12)
        let wide = name.map { Double(NSAttributedString(string: $0, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium)]).size().width) } ?? 70
        let lines = (wide > most * 0.8 ? 2.0 : 1) + (info ? 1 : 0), across = min(max(wide, info ? 80 : 0), most) + 10, high = lines * line + 8
        return below ? CGRect(x: icon.midX - across / 2, y: icon.maxY, width: across, height: high)
            : CGRect(x: icon.maxX, y: icon.midY - high / 2, width: across + 8, height: high)
    }
}
