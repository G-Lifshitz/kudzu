import CoreGraphics
import Foundation

typealias CFArray = [CGColor]

struct CGColor: Equatable {
    let r, g, b, alpha: Double
    init(srgbRed r: Double, green g: Double, blue b: Double, alpha: Double) { self.r = r; self.g = g; self.b = b; self.alpha = alpha }
    func copy(alpha a: Double) -> CGColor? { CGColor(srgbRed: r, green: g, blue: b, alpha: a) }
    var components: [Double]? { [r, g, b, alpha] }
}

/// Everything is sRGB.
struct CGColorSpace {
    static let sRGB = "sRGB"
    init?(name: String) {}
}

enum CGImageAlphaInfo: UInt32 { case premultipliedLast = 1 }
enum CGInterpolationQuality { case `default`, none, low, medium, high }
enum CGBlendMode { case normal, destinationIn, sourceAtop }
enum CGLineCap { case butt, round, square }
enum CGLineJoin { case miter, round, bevel }

struct CGGradientDrawingOptions: OptionSet {
    let rawValue: Int
    static let drawsBeforeStartLocation = CGGradientDrawingOptions(rawValue: 1), drawsAfterEndLocation = CGGradientDrawingOptions(rawValue: 2)
}

final class CGGradient {
    fileprivate let stops: [(at: Double, color: CGColor)]
    init?(colorsSpace: CGColorSpace?, colors: CFArray, locations: [CGFloat]) {
        guard !colors.isEmpty, colors.count == locations.count else { return nil }
        stops = zip(locations, colors).map { (Double($0), $1) }
    }
    fileprivate func color(_ t: Double) -> CGColor {
        guard let after = stops.firstIndex(where: { $0.at > t }) else { return stops[stops.count - 1].color }
        guard after > 0 else { return stops[0].color }
        let a = stops[after - 1], b = stops[after], q = (t - a.at) / (b.at - a.at)
        func mix(_ x: Double, _ y: Double) -> Double { x + (y - x) * q }
        return CGColor(srgbRed: mix(a.color.r, b.color.r), green: mix(a.color.g, b.color.g), blue: mix(a.color.b, b.color.b), alpha: mix(a.color.alpha, b.color.alpha))
    }
}

/// A finished picture: rows from the top, red, green, blue and alpha, with the colours already multiplied by alpha.
final class CGImage {
    let width, height: Int
    let bytes: [UInt8]
    init(width: Int, height: Int, bytes: [UInt8]) { self.width = width; self.height = height; self.bytes = bytes }
}

/// One pixel's colour, multiplied by its alpha, 0 to 1.
private typealias Ink = SIMD4<Float>

private extension CGColor {
    var ink: Ink { let a = Float(alpha); return Ink(Float(r) * a, Float(g) * a, Float(b) * a, a) }
}

/// A bitmap to draw on. As on the Mac, y goes up from the bottom left until it's flipped.
final class CGContext {
    let width, height: Int
    let colorSpace = CGColorSpace(name: CGColorSpace.sRGB)
    private let pixels: UnsafeMutablePointer<UInt8>
    private var whole: Box { Box(x0: 0, y0: 0, x1: width, y1: height) }

    private struct State {
        var ctm: CGAffineTransform
        var fill = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1), stroke = CGColor(srgbRed: 0, green: 0, blue: 0, alpha: 1)
        var lineWidth = 1.0, alpha = 1.0, smooth = true, blend = CGBlendMode.normal
        var quality = CGInterpolationQuality.default
        var limit: Box
        var clip: Mask?
        var shadow: (x: Double, y: Double, blur: Double, color: CGColor)?
    }
    private var state: State
    private var saved: [State] = []
    private var path = CGMutablePath()
    /// See-through sheets being drawn on, on top of the bitmap.
    private var sheets: [(ink: [Ink], state: State)] = []

    init?(data: UnsafeMutableRawPointer?, width: Int, height: Int, bitsPerComponent: Int, bytesPerRow: Int, space: CGColorSpace, bitmapInfo: UInt32) {
        guard data == nil, width > 0, height > 0, bitsPerComponent == 8, bytesPerRow == width * 4 else { return nil }
        self.width = width; self.height = height
        pixels = .allocate(capacity: width * height * 4)
        pixels.initialize(repeating: 0, count: width * height * 4)
        // From up to down.
        state = State(ctm: CGAffineTransform(a: 1, b: 0, c: 0, d: -1, tx: 0, ty: Double(height)), limit: Box(x0: 0, y0: 0, x1: width, y1: height))
    }
    deinit { pixels.deallocate() }

    var data: UnsafeMutableRawPointer? { UnsafeMutableRawPointer(pixels) }
    func makeImage() -> CGImage? { CGImage(width: width, height: height, bytes: Array(UnsafeBufferPointer(start: pixels, count: width * height * 4))) }

    // MARK: State

    var interpolationQuality: CGInterpolationQuality {
        get { state.quality }
        set { state.quality = newValue }
    }
    func saveGState() { saved.append(state) }
    func restoreGState() { if let last = saved.popLast() { state = last } }
    func translateBy(x: Double, y: Double) { state.ctm = state.ctm.translatedBy(x: x, y: y) }
    func scaleBy(x: Double, y: Double) { state.ctm = state.ctm.scaledBy(x: x, y: y) }
    func rotate(by angle: Double) { state.ctm = state.ctm.rotated(by: angle) }
    func setAlpha(_ a: Double) { state.alpha = max(0, min(1, a)) }
    func setBlendMode(_ m: CGBlendMode) { state.blend = m }
    func setShouldAntialias(_ on: Bool) { state.smooth = on }
    func setFillColor(_ c: CGColor) { state.fill = c }
    func setStrokeColor(_ c: CGColor) { state.stroke = c }
    func setLineWidth(_ w: Double) { state.lineWidth = w }
    // The art only draws round ends and corners.
    func setLineCap(_ c: CGLineCap) {}
    func setLineJoin(_ j: CGLineJoin) {}
    /// In pixels, whatever the scale. Up is positive.
    func setShadow(offset: CGSize, blur: Double, color: CGColor?) {
        state.shadow = color.flatMap { $0.alpha > 0 ? (Double(offset.width), -Double(offset.height), blur, $0) : nil }
    }

    // MARK: Drawing

    func addPath(_ p: CGPath) { path.addPath(p) }
    private func takePath() -> CGPath { defer { path = CGMutablePath() }; return path }

    func clip() { clip(Raster.fill(takePath().flat(state.ctm), in: state.limit, smooth: state.smooth)) }
    func clip(to rect: CGRect) { clip(Raster.fill(CGPath(rect: rect, transform: nil).flat(state.ctm), in: state.limit, smooth: state.smooth)) }
    private func clip(_ new: Mask) {
        var new = new
        if let old = state.clip { new.multiply(old) }
        state.clip = new; state.limit = state.limit.and(new.box)
    }

    func fillPath() { fill(takePath()) }
    func fillEllipse(in r: CGRect) { fill(CGPath(ellipseIn: r, transform: nil)) }
    private func fill(_ p: CGPath) {
        let ink = state.fill.ink
        put(Raster.fill(p.flat(state.ctm), in: reach, smooth: state.smooth)) { _, _ in ink }
    }

    func strokePath() { stroke(takePath()) }
    func strokeEllipse(in r: CGRect) { stroke(CGPath(ellipseIn: r, transform: nil)) }
    private func stroke(_ p: CGPath) {
        let ink = state.stroke.ink
        put(Raster.fill(Raster.stroke(p, width: state.lineWidth, state.ctm), in: reach, smooth: state.smooth)) { _, _ in ink }
    }

    /// Across everything that isn't clipped away.
    func drawLinearGradient(_ g: CGGradient, start: CGPoint, end: CGPoint, options: CGGradientDrawingOptions) {
        guard !state.limit.isEmpty else { return }
        var all = Mask(state.limit)
        for i in all.cover.indices { all.cover[i] = 1 }
        let back = state.ctm.inverted(), dx = Double(end.x - start.x), dy = Double(end.y - start.y), long = dx * dx + dy * dy
        // Looked up rather than worked out for each pixel.
        let shades = (0...255).map { g.color(Double($0) / 255).ink }
        put(all) { x, y in
            let p = back.apply(Double(x) + 0.5, Double(y) + 0.5)
            let t = long == 0 ? 0 : (Double(p.x - start.x) * dx + Double(p.y - start.y) * dy) / long
            return shades[Int(max(0, min(1, t)) * 255 + 0.5)]
        }
    }

    func draw(_ image: CGImage, in r: CGRect) {
        guard r.width > 0, r.height > 0 else { return }
        let back = state.ctm.inverted(), w = image.width, h = image.height, kx = Double(w) / Double(r.width), ky = Double(h) / Double(r.height)
        // Image pixels per pixel here. When it gets smaller, several are averaged.
        let stepX = hypot(back.a * kx, back.b * ky), stepY = hypot(back.c * kx, back.d * ky)
        let n = state.quality == .none ? 1 : max(1, min(8, Int(max(stepX, stepY).rounded(.up))))
        let blocky = state.quality == .none
        image.bytes.withUnsafeBufferPointer { b in
            func pixel(_ x: Int, _ y: Int) -> Ink {
                let i = (max(0, min(h - 1, y)) * w + max(0, min(w - 1, x))) * 4
                return Ink(Float(b[i]), Float(b[i + 1]), Float(b[i + 2]), Float(b[i + 3])) / 255
            }
            put(Raster.fill(CGPath(rect: r, transform: nil).flat(state.ctm), in: reach, smooth: state.smooth)) { x, y in
                var sum = Ink.zero
                for j in 0..<n {
                    for i in 0..<n {
                        let p = back.apply(Double(x) + (Double(i) + 0.5) / Double(n), Double(y) + (Double(j) + 0.5) / Double(n))
                        let u = Double(p.x - r.minX) * kx, v = Double(r.maxY - p.y) * ky
                        if blocky { sum += pixel(Int(u.rounded(.down)), Int(v.rounded(.down))); continue }
                        let fx = (u - 0.5).rounded(.down), fy = (v - 0.5).rounded(.down), qx = Float(u - 0.5 - fx), qy = Float(v - 0.5 - fy), ix = Int(fx), iy = Int(fy)
                        let top = pixel(ix, iy) * (1 - qx) + pixel(ix + 1, iy) * qx, bottom = pixel(ix, iy + 1) * (1 - qx) + pixel(ix + 1, iy + 1) * qx
                        sum += top * (1 - qy) + bottom * qy
                    }
                }
                return sum / Float(n * n)
            }
        }
    }

    func beginTransparencyLayer(auxiliaryInfo: Any?) {
        sheets.append(([Ink](repeating: .zero, count: width * height), state))
        saveGState()
        state.alpha = 1; state.shadow = nil; state.blend = .normal
    }
    func endTransparencyLayer() {
        guard let sheet = sheets.popLast() else { return }
        restoreGState()
        state = sheet.state
        var all = Mask(reach)
        for i in all.cover.indices { all.cover[i] = 1 }
        let w = width
        put(all) { x, y in sheet.ink[y * w + x] }
    }

    // MARK: Putting it on the bitmap

    /// How far away something can be and still show, because of its shadow.
    private var reach: Box {
        guard let s = state.shadow else { return state.limit }
        return state.limit.grown(Int((s.blur * 2 + max(abs(s.x), abs(s.y))).rounded(.up)) + 3).and(whole)
    }

    private func put(_ mask: Mask, _ ink: (Int, Int) -> Ink) {
        guard !mask.box.isEmpty else { return }
        if let s = state.shadow {
            var cast = mask
            for y in 0..<mask.box.height {
                for x in 0..<mask.box.width where mask.cover[y * mask.box.width + x] > 0 { cast.cover[y * mask.box.width + x] *= ink(x + mask.box.x0, y + mask.box.y0).w }
            }
            // The whole pixels of the offset move it, and what's left is blended between two rows.
            let soft = cast.blurred(s.blur / 2), dy = s.y.rounded(.down), part = Float(s.y - dy), dx = Int(s.x.rounded()), row = Int(dy), color = s.color.ink
            var moved = Mask(Box(x0: soft.box.x0 + dx, y0: soft.box.y0 + row, x1: soft.box.x1 + dx, y1: soft.box.y1 + row + 1).and(state.limit))
            for y in moved.box.y0..<max(moved.box.y0, moved.box.y1) {
                for x in moved.box.x0..<max(moved.box.x0, moved.box.x1) {
                    moved.cover[(y - moved.box.y0) * moved.box.width + x - moved.box.x0] = soft.at(x - dx, y - row) * (1 - part) + soft.at(x - dx, y - row - 1) * part
                }
            }
            blend(moved) { _, _ in color }
        }
        blend(mask, ink)
    }

    private func blend(_ mask: Mask, _ ink: (Int, Int) -> Ink) {
        let box = mask.box.and(state.limit)
        guard !box.isEmpty else { return }
        let clip = state.clip, alpha = Float(state.alpha), mode = state.blend, onSheet = !sheets.isEmpty
        for y in box.y0..<box.y1 {
            for x in box.x0..<box.x1 {
                var c = mask.cover[(y - mask.box.y0) * mask.box.width + x - mask.box.x0]
                guard c > 0.001 else { continue }
                if let clip { c *= clip.at(x, y) }
                c = min(1, c)
                guard c > 0 else { continue }
                let i = y * width + x, o = i * 4
                let below = onSheet ? sheets[sheets.count - 1].ink[i] : Ink(Float(pixels[o]), Float(pixels[o + 1]), Float(pixels[o + 2]), Float(pixels[o + 3])) / 255
                let s = ink(x, y) * alpha
                let new: Ink
                switch mode {
                case .normal: new = s * c + below * (1 - s.w * c)
                case .sourceAtop: new = s * c * below.w + below * (1 - s.w * c)
                case .destinationIn: new = below * (1 - c + s.w * c)
                }
                if onSheet { sheets[sheets.count - 1].ink[i] = new; continue }
                let b = (new * 255).rounded(.toNearestOrAwayFromZero).clamped(lowerBound: .zero, upperBound: Ink(repeating: 255))
                pixels[o] = UInt8(b.x); pixels[o + 1] = UInt8(b.y); pixels[o + 2] = UInt8(b.z); pixels[o + 3] = UInt8(b.w)
            }
        }
    }
}
