import CoreGraphics
import Foundation

// The part of Apple's CoreGraphics that Kudzu's art uses, under the same names, so that
// Sources/Kudzu/Art compiles for Windows as it is. Nothing here knows about Windows.

struct CGAffineTransform {
    var a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0
    static let identity = CGAffineTransform()

    init() {}
    init(a: Double, b: Double, c: Double, d: Double, tx: Double, ty: Double) { self.a = a; self.b = b; self.c = c; self.d = d; self.tx = tx; self.ty = ty }
    init(translationX x: Double, y: Double) { tx = x; ty = y }
    init(scaleX x: Double, y: Double) { a = x; d = y }
    init(rotationAngle q: Double) { a = cos(q); b = sin(q); c = -sin(q); d = cos(q) }

    /// This one first, then `t`.
    func concatenating(_ t: CGAffineTransform) -> CGAffineTransform {
        CGAffineTransform(a: a * t.a + b * t.c, b: a * t.b + b * t.d, c: c * t.a + d * t.c, d: c * t.b + d * t.d,
                          tx: tx * t.a + ty * t.c + t.tx, ty: tx * t.b + ty * t.d + t.ty)
    }
    func translatedBy(x: Double, y: Double) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
    func scaledBy(x: Double, y: Double) -> CGAffineTransform { CGAffineTransform(scaleX: x, y: y).concatenating(self) }
    func rotated(by q: Double) -> CGAffineTransform { CGAffineTransform(rotationAngle: q).concatenating(self) }

    var determinant: Double { a * d - b * c }
    func inverted() -> CGAffineTransform {
        let k = determinant
        guard k != 0 else { return self }
        return CGAffineTransform(a: d / k, b: -b / k, c: -c / k, d: a / k, tx: (c * ty - d * tx) / k, ty: (b * tx - a * ty) / k)
    }
    func apply(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: a * x + c * y + tx, y: b * x + d * y + ty) }
    func apply(_ p: CGPoint) -> CGPoint { apply(Double(p.x), Double(p.y)) }
}

class CGPath {
    enum Step {
        case move(CGPoint), line(CGPoint), curve(CGPoint, CGPoint, CGPoint), close
    }
    fileprivate(set) var steps: [Step] = []
    fileprivate var start = CGPoint.zero, current = CGPoint.zero

    fileprivate init() {}

    init(rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) { rectangle(rect) }
    init(ellipseIn rect: CGRect, transform: UnsafePointer<CGAffineTransform>?) { ellipse(rect) }
    init(roundedRect rect: CGRect, cornerWidth: Double, cornerHeight: Double, transform: UnsafePointer<CGAffineTransform>?) { rounded(rect, cornerWidth, cornerHeight) }

    var isEmpty: Bool { steps.isEmpty }

    /// Around every point of the path, those that only steer a curve included.
    var boundingBox: CGRect {
        var x0 = Double.infinity, y0 = x0, x1 = -x0, y1 = -x0
        func take(_ p: CGPoint) { x0 = min(x0, p.x); y0 = min(y0, p.y); x1 = max(x1, p.x); y1 = max(y1, p.y) }
        for s in steps {
            switch s {
            case .move(let p), .line(let p): take(p)
            case .curve(let p, let q, let r): take(p); take(q); take(r)
            case .close: break
            }
        }
        return x0 > x1 ? .zero : CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }

    // MARK: Building

    fileprivate func go(_ p: CGPoint) { steps.append(.move(p)); start = p; current = p }
    fileprivate func line(_ p: CGPoint) { if steps.isEmpty { go(p) } else { steps.append(.line(p)); current = p } }
    fileprivate func curve(_ a: CGPoint, _ b: CGPoint, _ p: CGPoint) { if steps.isEmpty { go(a) }; steps.append(.curve(a, b, p)); current = p }
    fileprivate func close() { if !steps.isEmpty { steps.append(.close); current = start } }

    fileprivate func rectangle(_ r: CGRect) {
        go(CGPoint(x: r.minX, y: r.minY)); line(CGPoint(x: r.maxX, y: r.minY)); line(CGPoint(x: r.maxX, y: r.maxY)); line(CGPoint(x: r.minX, y: r.maxY)); close()
    }

    /// How far along its tangents a quarter circle's curve is steered.
    fileprivate static let quarter = 0.552_284_749_830_793_4

    fileprivate func ellipse(_ r: CGRect) {
        rounded(r, Double(r.width) / 2, Double(r.height) / 2)
    }

    fileprivate func rounded(_ r: CGRect, _ w: Double, _ h: Double) {
        let x0 = Double(r.minX), x1 = Double(r.maxX), y0 = Double(r.minY), y1 = Double(r.maxY), k = 1 - Self.quarter
        func p(_ x: Double, _ y: Double) -> CGPoint { CGPoint(x: x, y: y) }
        go(p(x1, (y0 + y1) / 2))
        line(p(x1, y1 - h)); curve(p(x1, y1 - h * k), p(x1 - w * k, y1), p(x1 - w, y1))
        line(p(x0 + w, y1)); curve(p(x0 + w * k, y1), p(x0, y1 - h * k), p(x0, y1 - h))
        line(p(x0, y0 + h)); curve(p(x0, y0 + h * k), p(x0 + w * k, y0), p(x0 + w, y0))
        line(p(x1 - w, y0)); curve(p(x1 - w * k, y0), p(x1, y0 + h * k), p(x1, y0 + h))
        close()
    }

    // MARK: Flattening

    struct Line { var points: [CGPoint]; var closed: Bool }

    /// Straight pieces, after `t`, that stay within `error` of the real curves.
    func flat(_ t: CGAffineTransform, error: Double = 0.1) -> [Line] {
        var out: [Line] = [], now = Line(points: [], closed: false)
        func done() { if !now.points.isEmpty { out.append(now) }; now = Line(points: [], closed: false) }
        for s in steps {
            switch s {
            case .move(let p): done(); now.points = [t.apply(p)]
            case .line(let p): now.points.append(t.apply(p))
            case .curve(let a, let b, let p):
                let p0 = now.points.last ?? t.apply(a), p1 = t.apply(a), p2 = t.apply(b), p3 = t.apply(p)
                let bend = max(hypot(p0.x - 2 * p1.x + p2.x, p0.y - 2 * p1.y + p2.y), hypot(p1.x - 2 * p2.x + p3.x, p1.y - 2 * p2.y + p3.y))
                let n = max(1, min(200, Int((0.75 * Double(bend) / error).squareRoot().rounded(.up))))
                for i in 1...n {
                    let q = Double(i) / Double(n), u = 1 - q, k0 = u * u * u, k1 = 3 * u * u * q, k2 = 3 * u * q * q, k3 = q * q * q
                    let x: Double = k0 * p0.x + k1 * p1.x + k2 * p2.x + k3 * p3.x, y: Double = k0 * p0.y + k1 * p1.y + k2 * p2.y + k3 * p3.y
                    now.points.append(CGPoint(x: x, y: y))
                }
            case .close:
                guard let first = now.points.first else { continue }
                now.closed = true; done()
                now.points = [first]   // whatever follows without a move starts here
            }
        }
        // A point left by closing isn't something to draw.
        if now.points.count > 1 { done() } else if case .move? = steps.last { done() }
        return out
    }
}

final class CGMutablePath: CGPath {
    override init() { super.init() }

    func move(to p: CGPoint) { go(p) }
    func addLine(to p: CGPoint) { line(p) }
    func addLines(between points: [CGPoint]) { for (i, p) in points.enumerated() { if i == 0 { go(p) } else { line(p) } } }
    func addCurve(to p: CGPoint, control1 a: CGPoint, control2 b: CGPoint) { curve(a, b, p) }
    func addQuadCurve(to p: CGPoint, control c: CGPoint) {
        let s = current
        curve(CGPoint(x: s.x + (c.x - s.x) * 2 / 3, y: s.y + (c.y - s.y) * 2 / 3), CGPoint(x: p.x + (c.x - p.x) * 2 / 3, y: p.y + (c.y - p.y) * 2 / 3), p)
    }
    func closeSubpath() { close() }
    func addRect(_ r: CGRect) { rectangle(r) }
    func addEllipse(in r: CGRect) { ellipse(r) }
    func addRoundedRect(in r: CGRect, cornerWidth: Double, cornerHeight: Double) { rounded(r, cornerWidth, cornerHeight) }

    func addPath(_ other: CGPath, transform t: CGAffineTransform = .identity) {
        for s in other.steps {
            switch s {
            case .move(let p): go(t.apply(p))
            case .line(let p): line(t.apply(p))
            case .curve(let a, let b, let p): curve(t.apply(a), t.apply(b), t.apply(p))
            case .close: close()
            }
        }
    }

    /// Goes on from where the path is, or starts there if it's empty.
    func addArc(center: CGPoint, radius r: Double, startAngle: Double, endAngle: Double, clockwise: Bool, transform t: CGAffineTransform = .identity) {
        var sweep = endAngle - startAngle
        let whole = 2 * Double.pi
        if clockwise { if sweep <= -whole { sweep = -whole } else { while sweep > 0 { sweep -= whole } } }
        else { if sweep >= whole { sweep = whole } else { while sweep < 0 { sweep += whole } } }
        let n = max(1, Int((abs(sweep) / (.pi / 2) - 1e-9).rounded(.up))), step = sweep / Double(n), k = 4 / 3 * tan(step / 4)
        let cx = Double(center.x), cy = Double(center.y)
        line(t.apply(cx + cos(startAngle) * r, cy + sin(startAngle) * r))
        for i in 0..<n {
            let a = startAngle + Double(i) * step, b = a + step
            curve(t.apply(cx + (cos(a) - k * sin(a)) * r, cy + (sin(a) + k * cos(a)) * r),
                  t.apply(cx + (cos(b) + k * sin(b)) * r, cy + (sin(b) - k * cos(b)) * r), t.apply(cx + cos(b) * r, cy + sin(b) * r))
        }
    }
}
