import CoreGraphics
import Foundation

/// A box of whole pixels.
struct Box: Equatable {
    var x0, y0, x1, y1: Int
    var isEmpty: Bool { x1 <= x0 || y1 <= y0 }
    var width: Int { max(0, x1 - x0) }
    var height: Int { max(0, y1 - y0) }
    func and(_ o: Box) -> Box { Box(x0: max(x0, o.x0), y0: max(y0, o.y0), x1: min(x1, o.x1), y1: min(y1, o.y1)) }
    func grown(_ n: Int) -> Box { Box(x0: x0 - n, y0: y0 - n, x1: x1 + n, y1: y1 + n) }
    func moved(_ x: Int, _ y: Int) -> Box { Box(x0: x0 + x, y0: y0 + y, x1: x1 + x, y1: y1 + y) }
}

/// How much of each pixel in a box is covered, 0 to 1.
struct Mask {
    let box: Box
    var cover: [Float]
    init(_ box: Box) { self.box = box; cover = [Float](repeating: 0, count: box.width * box.height) }

    mutating func multiply(_ o: Mask) {
        for y in box.y0..<max(box.y0, box.y1) {
            for x in box.x0..<max(box.x0, box.x1) {
                let i = (y - box.y0) * box.width + x - box.x0
                if cover[i] > 0 { cover[i] *= o.at(x, y) }
            }
        }
    }
    func at(_ x: Int, _ y: Int) -> Float {
        x < box.x0 || y < box.y0 || x >= box.x1 || y >= box.y1 ? 0 : cover[(y - box.y0) * box.width + x - box.x0]
    }

    /// About what a Gaussian blur does, with three box blurs.
    func blurred(_ sigma: Double) -> Mask {
        guard sigma > 0.05 else { return self }
        // Each box blur of this radius, a part of a pixel included, adds a third of the variance.
        let want = sigma * sigma, r = ((want * 4 + 1).squareRoot() - 1) / 2, whole = Int(r), part = Float(r - Double(whole))
        let pad = 3 * (whole + 1)
        var a = Mask(box.grown(pad))
        for y in 0..<box.height { for x in 0..<box.width { a.cover[(y + pad) * a.box.width + x + pad] = cover[y * box.width + x] } }
        let w = a.box.width, h = a.box.height, scale = 1 / (2 * Float(whole) + 1 + 2 * part)
        var line = [Float](repeating: 0, count: max(w, h))
        func blur(_ start: Int, _ step: Int, _ n: Int) {
            for i in 0..<n { line[i] = a.cover[start + i * step] }
            func l(_ i: Int) -> Float { i < 0 || i >= n ? 0 : line[i] }
            var sum: Float = 0
            for i in 0...whole { sum += l(i) }
            for i in 0..<n {
                a.cover[start + i * step] = max(0, sum + part * (l(i - whole - 1) + l(i + whole + 1))) * scale
                sum += l(i + whole + 1) - l(i - whole)
            }
        }
        for _ in 0..<3 {
            for y in 0..<h { blur(y * w, 1, w) }
            for x in 0..<w { blur(x, w, h) }
        }
        return a
    }
}

enum Raster {
    /// Rows looked at within each pixel. Sideways it's exact.
    private static let rows = 8

    /// What's inside the lines, by the nonzero rule, as far as it's inside `limit`.
    static func fill(_ lines: [CGPath.Line], in limit: Box, smooth: Bool = true) -> Mask {
        var x0 = Double.infinity, y0 = x0, x1 = -x0, y1 = -x0
        for l in lines { for p in l.points { x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y) } }
        guard x0 < x1 || y0 < y1, x0.isFinite, y0.isFinite, x1.isFinite, y1.isFinite else { return Mask(Box(x0: 0, y0: 0, x1: 0, y1: 0)) }
        func whole(_ v: Double) -> Int { Int(max(-1e6, min(1e6, v))) }
        let box = limit.and(Box(x0: whole(x0.rounded(.down)), y0: whole(y0.rounded(.down)), x1: whole(x1.rounded(.up)), y1: whole(y1.rounded(.up))))
        var mask = Mask(box)
        guard !box.isEmpty else { return mask }

        let n = smooth ? rows : 1, per = Double(n), count = box.height * n, w = box.width
        var hits = [[(x: Double, way: Int)]](repeating: [], count: count)
        for l in lines where l.points.count > 1 {
            var a = l.points[l.points.count - 1]
            for b in l.points {
                defer { a = b }
                guard a.y != b.y else { continue }
                let down = a.y < b.y, top = down ? a : b, end = down ? b : a
                // Rows are looked at along their middle.
                let first = max(0, whole(((top.y - Double(box.y0)) * per - 0.5).rounded(.up))), last = min(count, whole(((end.y - Double(box.y0)) * per - 0.5).rounded(.up)))
                guard first < last else { continue }
                let slope: Double = (end.x - top.x) / (end.y - top.y)
                for r in first..<last {
                    let y = Double(box.y0) + (Double(r) + 0.5) / per
                    hits[r].append((top.x + (y - top.y) * slope - Double(box.x0), down ? 1 : -1))
                }
            }
        }
        let share = Float(1 / per)
        mask.cover.withUnsafeMutableBufferPointer { cover in
            for r in 0..<count where hits[r].count > 1 {
                let row = hits[r].sorted { $0.x < $1.x }, base = r / n * w
                var winding = 0, from = 0.0
                for h in row {
                    if winding == 0 { from = h.x }
                    winding += h.way
                    guard winding == 0 else { continue }
                    let lo = max(0, from), hi = min(Double(w), h.x)
                    guard lo < hi else { continue }
                    guard smooth else {
                        let i = Int((lo - 0.5).rounded(.up)), j = Int((hi - 0.5).rounded(.up))
                        if i < j { for x in i..<j { cover[base + x] = 1 } }
                        continue
                    }
                    let i = Int(lo), j = min(w - 1, Int(hi))
                    if i == j { cover[base + i] += Float(hi - lo) * share; continue }
                    cover[base + i] += Float(Double(i + 1) - lo) * share
                    if i + 1 < j { for x in i + 1..<j { cover[base + x] += share } }
                    cover[base + j] += Float(hi - Double(j)) * share
                }
            }
        }
        return mask
    }

    /// The outline of a stroke `width` wide with round ends and corners, to be filled.
    static func stroke(_ path: CGPath, width: Double, _ t: CGAffineTransform) -> [CGPath.Line] {
        let r = width / 2, size = abs(t.determinant).squareRoot()
        guard r > 0, size > 0 else { return [] }
        let turns = max(8, min(64, Int((Double.pi / acos(max(0, 1 - 0.05 / max(0.05, r * size)))).rounded(.up))))
        let flip = t.determinant < 0
        var out: [CGPath.Line] = []
        // Every piece goes the same way round, so where they overlap they add up instead of cancelling out.
        func add(_ points: [CGPoint]) { out.append(CGPath.Line(points: flip ? points.reversed().map(t.apply) : points.map(t.apply), closed: true)) }
        func dot(_ p: CGPoint) {
            add((0..<turns).map { let q = Double($0) / Double(turns) * 2 * .pi; return CGPoint(x: p.x + cos(q) * r, y: p.y + sin(q) * r) })
        }
        for l in path.flat(.identity, error: 0.1 / size) {
            var points: [CGPoint] = []
            for p in l.points where points.last != p { points.append(p) }
            if l.closed, points.count > 1, points.first == points.last { points.removeLast() }
            guard let first = points.first else { continue }
            guard points.count > 1 else { dot(first); continue }
            let n = l.closed ? points.count : points.count - 1
            var before: (x: Double, y: Double)?
            for i in 0..<n {
                let a = points[i], b = points[(i + 1) % points.count], length = Double(hypot(b.x - a.x, b.y - a.y))
                let ux = Double(b.x - a.x) / length, uy = Double(b.y - a.y) / length, nx = -uy * r, ny = ux * r
                add([CGPoint(x: a.x - nx, y: a.y - ny), CGPoint(x: b.x - nx, y: b.y - ny), CGPoint(x: b.x + nx, y: b.y + ny), CGPoint(x: a.x + nx, y: a.y + ny)])
                // The tiny bends of a flattened curve hardly need a joint, but skipping it would leave a nick in wide strokes.
                if i == 0 || before.map({ $0.x * ux + $0.y * uy < 0.9999 }) ?? true { dot(a) }
                before = (ux, uy)
            }
            if !l.closed { dot(points[points.count - 1]) }
        }
        return out
    }
}
