import CoreGraphics
import Foundation

/// A front garden with something wrong in the soil: the cottage, the fence, the graves, what
/// the plants look like that hold the line, and the mole that lives under it all.
enum LawnPainter {
    static let grass: Shades = (.hex(0x8CC84B), .hex(0x5FA845), .hex(0x2F8F4E))
    static let leaf: Shades = (.hex(0x5FA845), .hex(0x2F8F4E), .hex(0x1F6B45))
    static let soil: Shades = (.hex(0x967149), .hex(0x6C5837), .hex(0x4A3E35))
    static let stone: Shades = (.hex(0xB9C2C8), .hex(0x7F8999), .hex(0x565E6E))
    static let paint: Shades = (.hex(0xFFFFFF), .hex(0xF4EAD2), .hex(0xC0AE97))
    static let wood: Shades = (.hex(0xC98C4C), .hex(0x967149), .hex(0x583819))
    static let brick: Shades = (.hex(0xE39A55), .hex(0xB5653A), .hex(0x7A3C28))
    static let horn: Shades = (.hex(0xFFE08A), .hex(0xF0A04A), .hex(0xC96F33))
    static let steel: Shades = (.hex(0xB9C2C8), .hex(0x76828C), .hex(0x3D474F))
    static let ink = CGColor.hex(0x24160F)

    static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, round r: Double = 0) -> CGPath { BombsitePainter.box(x, y, w, h, round: r) }
    private static func round(_ x: Double, _ y: Double, _ rx: Double, _ ry: Double) -> CGPath { CGPath(ellipseIn: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2), transform: nil) }

    // MARK: Things that stand about

    /// The corner of a cottage, boarded up in a hurry. `w` wide, standing on `y`.
    static func cottage(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ style: ArtStyle) {
        let l = x - w * 0.42, wide = w * 0.84, eaves = y - h * 0.56
        b.solid(box(x + w * 0.16, y - h * 0.99, w * 0.1, h * 0.3), brick, style)   // the chimney
        b.solid(box(l, eaves, wide, y - eaves), paint, style)
        let gap = max(4, h * 0.052)
        for i in 1..<Int((y - eaves) / gap) { b.fill(box(l, eaves + Double(i) * gap, wide, style == .pixel ? 2 : 0.8), .hex(0xC0AE97, style == .pixel ? 1 : 0.7)) }
        b.fill(box(l, y - h * 0.05, wide, h * 0.05), stone.main)
        // The roof, tile by tile.
        let roof = shape { p in p.move(to: pt(x - w * 0.5, eaves + h * 0.03)); p.addLine(to: pt(x - w * 0.34, y - h * 0.9)); p.addLine(to: pt(x + w * 0.34, y - h * 0.9)); p.addLine(to: pt(x + w * 0.5, eaves + h * 0.03)); p.closeSubpath() }
        b.solid(roof, brick, style)
        b.isolated {
            b.ctx.addPath(roof); b.ctx.clip()
            for row in 0..<5 {
                let ry = y - h * 0.83 + Double(row) * h * 0.075, s = w * 0.066
                b.stroke(shape { p in for i in -1..<17 { let tx = x - w * 0.5 + (Double(i) + (row % 2 == 0 ? 0 : 0.5)) * s; p.move(to: pt(tx, ry)); p.addQuadCurve(to: pt(tx + s, ry), control: pt(tx + s / 2, ry + s * 0.7)) } }, brick.dark, style == .pixel ? 2 : 1)
            }
        }
        // A door that won't open again soon.
        let dw = w * 0.17, dh = h * 0.38, dx = x - w * 0.24
        b.solid(box(dx - dw / 2 - 3, y - dh - 3, dw + 6, dh + 3, round: 2), paint, style)
        b.solid(box(dx - dw / 2, y - dh, dw, dh, round: 1.5), (.hex(0x4B9384), .hex(0x2F6B63), .hex(0x173D2B)), style)
        b.circle(dx + dw * 0.3, y - dh * 0.44, 1.8, .hex(0xFFC933))
        for (q, turn) in [(0.76, -0.12), (0.5, 0.1), (0.24, -0.06)] { plank(b, dx, y - dh * q, dw * 1.5, turn, style) }
        // Someone's home.
        let wx = x + w * 0.19, ww = w * 0.24, wh = h * 0.21, wy = y - h * 0.4
        b.solid(box(wx - ww / 2 - 3, wy - 3, ww + 6, wh + 6, round: 1.5), paint, style)
        b.fill(box(wx - ww / 2, wy, ww, wh), .hex(0xFFC933)); b.fill(box(wx - ww / 2, wy, ww, wh * 0.4), .hex(0xFFE08A))
        b.fill(shape { p in p.addPath(round(wx + ww * 0.2, wy + wh * 0.62, wh * 0.17, wh * 0.2)); p.addPath(box(wx + ww * 0.2 - wh * 0.28, wy + wh * 0.8, wh * 0.56, wh * 0.2, round: 2)) }, .hex(0x583819))
        b.fill(box(wx - 1, wy, 2, wh), paint.main); b.fill(box(wx - ww / 2, wy + wh * 0.48, ww, 2), paint.main)
        plank(b, wx, wy + wh * 0.16, ww * 1.24, 0.09, style)
        b.solid(box(wx - ww / 2 - 4, wy + wh + 3, ww + 8, h * 0.05, round: 1.5), wood, style)
        for i in 0..<5 { BackdropPainter.blossom(b, wx - ww / 2 + (Double(i) + 0.5) * ww / 5, wy + wh + 1 - Double(i % 2) * 2, 4, i % 3, style) }
        // Ivy round the corner.
        for i in 0..<9 { let q = Double(i) / 8; BackdropPainter.leafBlade(b, l + wide - 2 + sin(q * 9) * 4, y - q * h * 0.48, 10 - q * 3, i % 2 == 0 ? -0.5 : -2.6, style, tone: i % 3) }
    }

    static func plank(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ turn: Double, _ style: ArtStyle) {
        guard w > 4 else { return }
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: turn)
            let t = max(3.4, w * 0.15)
            b.solid(shape { p in p.addLines(between: [pt(-w / 2, -t / 2), pt(w / 2 - 1.5, -t / 2), pt(w / 2, 0), pt(w / 2 - 2, t / 2), pt(-w / 2 + 1, t / 2), pt(-w / 2 - 1, 0)]); p.closeSubpath() }, wood, style)
            for d in [-1.0, 1] { b.circle(d * (w / 2 - 3.4), 0, max(0.7, t * 0.15), .hex(0x3D474F)) }
            guard style != .pixel else { return }
            b.stroke(shape { p in p.move(to: pt(-w * 0.3, -t * 0.1)); p.addQuadCurve(to: pt(w * 0.24, 0), control: pt(0, t * 0.28)) }, wood.dark, 0.5)
        }
    }

    /// `n` pickets, some of them no longer straight.
    static func fence(_ b: Brush, _ x: Double, _ y: Double, _ n: Int, _ h: Double, _ style: ArtStyle) {
        let gap = h * 0.36, l = x - Double(n - 1) * gap / 2
        for q in [0.34, 0.72] { b.solid(box(l - gap * 0.6, y - h * q, Double(n) * gap + gap * 0.2, h * 0.09), paint, style) }
        for i in 0..<n {
            b.isolated {
                b.ctx.translateBy(x: l + Double(i) * gap, y: y); b.ctx.rotate(by: [0, 0.03, -0.02, 0.2, 0, -0.05][i % 6])
                let w = gap * 0.3, tall = h * (i % 5 == 2 ? 0.74 : 1)
                b.solid(shape { p in p.addLines(between: [pt(-w, 1), pt(-w, -tall + w), pt(0, -tall), pt(w, -tall + w), pt(w, 1)]); p.closeSubpath() }, paint, style)
            }
        }
    }

    static func letterbox(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle) {
        b.solid(box(x - h * 0.05, y - h * 0.7, h * 0.1, h * 0.7), wood, style)
        b.isolated {
            b.ctx.translateBy(x: x, y: y - h * 0.7); b.ctx.rotate(by: -0.12)
            let w = h * 0.6, t = h * 0.32
            b.solid(shape { p in p.move(to: pt(-w / 2, 0)); p.addLine(to: pt(-w / 2, -t * 0.5)); p.addCurve(to: pt(-w * 0.08, -t * 0.5), control1: pt(-w / 2, -t * 1.15), control2: pt(-w * 0.08, -t * 1.15)); p.addLine(to: pt(w / 2, -t * 0.5)); p.addLine(to: pt(w / 2, 0)); p.closeSubpath() }, (.hex(0x7FB8FF), .hex(0x3F6394), .hex(0x24365E)), style)
            b.solid(shape { p in p.move(to: pt(-w * 0.28, -t)); p.addLine(to: pt(w * 0.28, -t)); p.addQuadCurve(to: pt(w / 2, -t * 0.5), control: pt(w / 2, -t)); p.addLine(to: pt(-w * 0.08, -t * 0.5)); p.addQuadCurve(to: pt(-w * 0.28, -t), control: pt(-w * 0.1, -t)); p.closeSubpath() }, (.hex(0x7FB8FF), .hex(0x3F6394), .hex(0x24365E)), style)
            b.fill(box(-w * 0.42, -t * 0.42, w * 0.26, t * 0.2), .hex(0xFFF6E6))
            b.fill(box(w * 0.2, -t * 1.3, 1.8, t * 0.8), .hex(0xDC3F36)); b.fill(box(w * 0.2, -t * 1.35, w * 0.16, t * 0.34), .hex(0xDC3F36))
        }
    }

    /// `kind` picks the shape. The soil in front of it is freshly turned.
    static func grave(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ kind: Int, _ style: ArtStyle, mound: Bool = true) {
        guard h > 4 else { return }
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: [-0.07, 0.09, -0.02][kind % 3])
            let w = h * [0.7, 0.62, 0.8][kind % 3]
            let slab = shape { p in
                p.move(to: pt(-w / 2, 2))
                switch kind % 3 {
                case 0: p.addLine(to: pt(-w / 2, -h * 0.62)); p.addCurve(to: pt(w / 2, -h * 0.62), control1: pt(-w / 2, -h * 1.13), control2: pt(w / 2, -h * 1.13))
                case 1: p.addLine(to: pt(-w / 2, -h * 0.76)); p.addLine(to: pt(0, -h)); p.addLine(to: pt(w * 0.2, -h * 0.92)); p.addLine(to: pt(w * 0.26, -h * 0.72)); p.addLine(to: pt(w / 2, -h * 0.68))   // a corner's gone
                default: p.addLine(to: pt(-w / 2, -h * 0.5)); p.addQuadCurve(to: pt(-w * 0.26, -h * 0.72), control: pt(-w * 0.3, -h * 0.5)); p.addCurve(to: pt(w * 0.26, -h * 0.72), control1: pt(-w * 0.24, -h * 1.06), control2: pt(w * 0.24, -h * 1.06)); p.addQuadCurve(to: pt(w / 2, -h * 0.5), control: pt(w * 0.3, -h * 0.5))
                }
                p.addLine(to: pt(w / 2, 2)); p.closeSubpath()
            }
            b.solid(slab, stone, style)
            // Nobody can read it any more.
            b.stroke(shape { p in for (q, k) in [(0.62, 0.22), (0.48, 0.3), (0.35, 0.18)] { p.move(to: pt(-w * k, -h * q)); p.addLine(to: pt(w * k, -h * q)) } }, stone.dark, max(1, h * 0.05))
            b.isolated { b.ctx.addPath(slab); b.ctx.clip(); for (dx, dy, s) in [(-0.46, -0.1, 0.2), (0.34, -0.02, 0.16), (-0.4, -0.62, 0.13)] { b.circle(dx * w, dy * h, s * h, grass.dark) } }
        }
        if mound { molehill(b, x, y + 2, h * 0.95, style) }
    }

    /// Loose soil, `w` wide.
    static func molehill(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ style: ArtStyle) {
        guard w > 2 else { return }
        b.solid(shape { p in p.move(to: pt(x - w / 2, y)); p.addCurve(to: pt(x, y - w * 0.3), control1: pt(x - w * 0.36, y - w * 0.06), control2: pt(x - w * 0.26, y - w * 0.3)); p.addCurve(to: pt(x + w / 2, y), control1: pt(x + w * 0.24, y - w * 0.3), control2: pt(x + w * 0.38, y - w * 0.08)); p.closeSubpath() }, soil, style)
        for (dx, dy, s) in [(-0.2, 0.1, 0.05), (0.1, 0.16, 0.06), (0.26, 0.05, 0.045), (-0.04, 0.05, 0.04)] { b.circle(x + dx * w, y - dy * w, s * w, dx > 0 ? soil.dark : soil.light) }
    }

    // MARK: The garden's side

    /// Bell-mouthed, on a thick stem, looking right. Its mouth is at `bell`. `kick` is how far it throws itself back.
    static let bell = CGPoint(x: 21, y: 38)
    static func trumpet(_ b: Brush, _ style: ArtStyle, kick: Double = 0) {
        for (dx, a) in [(-2.0, -2.75), (2, -0.42), (-1, -2.2), (1, -0.95)] { BackdropPainter.leafBlade(b, dx, -1, 22, a, style, tone: dx > 0 ? 1 : 0) }
        let neck = pt(-3 - kick * 5, -37 + kick * 3)
        b.stroke(shape { p in p.move(to: pt(0, 1)); p.addCurve(to: neck, control1: pt(5, -13), control2: pt(-10 - kick * 4, -20)) }, leaf.dark, 5.4)
        b.stroke(shape { p in p.move(to: pt(0, 1)); p.addCurve(to: neck, control1: pt(5, -13), control2: pt(-10 - kick * 4, -20)) }, leaf.light, 3)
        b.isolated {
            b.ctx.translateBy(x: neck.x, y: neck.y); b.ctx.rotate(by: -0.06 - kick * 0.3)
            b.ctx.scaleBy(x: 1 - kick * 0.16, y: 1 + kick * 0.12)
            b.solid(shape { p in p.move(to: pt(-6, -3)); p.addCurve(to: pt(20, -13), control1: pt(4, -6), control2: pt(13, -6)); p.addQuadCurve(to: pt(20, 12), control: pt(26, 0)); p.addCurve(to: pt(-6, 4), control1: pt(13, 6), control2: pt(4, 7)); p.closeSubpath() }, horn, style)
            b.fill(round(20.6, -0.4, 4.2, 12), horn.dark); b.fill(round(21.4, -0.4, 2.6, 8.6), .hex(0x7A3C28))
            b.stroke(shape { p in for dy in [-1.6, 2.4] { p.move(to: pt(-2, dy * 0.6)); p.addLine(to: pt(15, dy * 1.8)) } }, horn.dark, style == .pixel ? 1.6 : 0.9)
            for (dy, a) in [(-3.0, -2.6), (3, 2.7), (0, 3.1)] { BackdropPainter.leafBlade(b, 0, dy, 9, a, style, tone: 1) }   // where it's held
        }
    }

    /// A thorny bush, for those who get that far.
    static func bramble(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ style: ArtStyle) {
        var r = SeededRandom(17)
        for i in 0..<7 {
            let q = Double(i) / 6 * 2 - 1, from = pt(x + q * w * 0.42, y + 1), to = pt(x - q * w * 0.36 + r.next(-3, 3), y + 1), high = y - w * r.next(0.55, 1.05)
            b.stroke(shape { p in p.move(to: from); p.addQuadCurve(to: to, control: pt(x + q * w * 0.4, high)) }, i % 2 == 0 ? .hex(0x7A3C28) : leaf.dark, style == .pixel ? 2.4 : 2)
            for k in 1...5 {
                let t = Double(k) / 6, u = 1 - t
                let cx: Double = u * u * from.x + 2 * u * t * (x + q * w * 0.4) + t * t * to.x, cy: Double = u * u * from.y + 2 * u * t * high + t * t * to.y
                if k % 2 == 0 { BackdropPainter.leafBlade(b, cx, cy, w * 0.17, r.next(-2.8, -0.3), style, tone: k % 3) } else { b.fill(shape { p in p.move(to: pt(cx - 1.4, cy)); p.addLine(to: pt(cx + 1.4, cy)); p.addLine(to: pt(cx + r.next(-2, 2), cy - 4.4)); p.closeSubpath() }, paint.dark) }
            }
        }
        for (dx, dy) in [(-0.26, 0.3), (0.2, 0.42), (0.02, 0.2)] { for (ex, ey) in [(0.0, 0.0), (2, 0.6), (1, -1.6)] { b.circle(x + dx * w + ex, y - dy * w + ey, 1.7, .hex(0x6A4FB0)) } }
    }

    static func seed(_ b: Brush, _ style: ArtStyle) {
        b.solid(round(0, 0, 4.6, 3.8), (.hex(0xC98C4C), .hex(0x8A4B22), .hex(0x4A3E35)), style)
        b.stroke(shape { p in for d in [-1.0, 1] { p.move(to: pt(-3, d * 0.6)); p.addQuadCurve(to: pt(3, d * 0.6), control: pt(0, d * 3)) } }, .hex(0xF7DCA4), 0.8)
    }

    /// Drives itself, looking right. Older than it should be.
    static func mower(_ b: Brush, _ style: ArtStyle) {
        b.solid(shape { p in p.move(to: pt(-22, -4)); p.addCurve(to: pt(-6, -20), control1: pt(-23, -14), control2: pt(-16, -20)); p.addLine(to: pt(4, -20)); p.addCurve(to: pt(23, -4), control1: pt(16, -20), control2: pt(22, -13)); p.closeSubpath() }, (.hex(0xE2513B), .hex(0xDC3F36), .hex(0xA81F1C)), style)
        b.fill(box(-22, -7, 44, 3.4, round: 1), steel.dark)
        b.solid(box(6, -16, 13, 7, round: 3), (.hex(0x3D474F), .hex(0x24303C), .hex(0x24160F)), style)
        for x in [9.4, 14.6] { b.circle(x, -12.4, 1.7, .hex(0xD9F27A)) }   // it can see you
        b.stroke(shape { p in p.move(to: pt(-13, -18)); p.addLine(to: pt(-16, -29)) }, steel.dark, 1.4); b.circle(-16, -30, 2.2, .hex(0xFFC933))
        b.isolated { b.ctx.translateBy(x: -5, y: -14); b.ctx.rotate(by: 0.7); b.fill(box(-5, -1.7, 10, 3.4, round: 1.6), .hex(0xF7DCA4)); b.circle(0, 0, 0.8, brick.main) }   // a plaster
        for x in [-14.0, 13] { b.solid(round(x, -3.6, 6, 6), (.hex(0x565E6E), .hex(0x3A3F4C), .hex(0x24160F)), style); b.circle(x, -3.6, 2.4, steel.light) }
        b.fill(shape { p in for i in 0..<5 { let x = -7 + Double(i) * 3.4; p.move(to: pt(x, -2)); p.addLine(to: pt(x + 3, -2)); p.addLine(to: pt(x + 1.5, 2)); p.closeSubpath() } }, steel.light)
    }

    /// A lantern somebody carved out of a turnip.
    static func turnip(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        for a in [-2.1, -1.57, -1.0] { BackdropPainter.leafBlade(b, x, y - s * 1.5, s * 0.95, a, style, tone: 1) }
        b.solid(shape { p in p.move(to: pt(x, y)); p.addCurve(to: pt(x - s, y - s), control1: pt(x - s * 0.5, y), control2: pt(x - s, y - s * 0.4)); p.addCurve(to: pt(x + s, y - s), control1: pt(x - s, y - s * 1.8), control2: pt(x + s, y - s * 1.8)); p.addCurve(to: pt(x, y), control1: pt(x + s, y - s * 0.4), control2: pt(x + s * 0.5, y)); p.closeSubpath() }, (.hex(0xD9C2FF), .hex(0xF4EAD2), .hex(0xC9B997)), style)
        for d in [-1.0, 1] { b.fill(shape { p in p.move(to: pt(x + d * s * 0.62, y - s * 1.2)); p.addLine(to: pt(x + d * s * 0.16, y - s * 0.96)); p.addLine(to: pt(x + d * s * 0.56, y - s * 0.86)); p.closeSubpath() }, .hex(0xFFC933)) }
        b.fill(shape { p in p.addLines(between: [pt(x - s * 0.6, y - s * 0.66), pt(x - s * 0.3, y - s * 0.52), pt(x - s * 0.12, y - s * 0.66), pt(x + s * 0.12, y - s * 0.5), pt(x + s * 0.32, y - s * 0.66), pt(x + s * 0.6, y - s * 0.66), pt(x + s * 0.24, y - s * 0.28), pt(x - s * 0.24, y - s * 0.28)]); p.closeSubpath() }, .hex(0xFFC933))
    }

    static func worm(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        let path = shape { p in p.move(to: pt(x - s * 0.5, y)); p.addCurve(to: pt(x + s * 0.1, y - s * 0.1), control1: pt(x - s * 0.3, y - s * 0.6), control2: pt(x - s * 0.1, y + s * 0.36)); p.addQuadCurve(to: pt(x + s * 0.45, y - s * 0.42), control: pt(x + s * 0.34, y - s * 0.6)) }
        b.stroke(path, .hex(0xB53E6E), s * 0.26); b.stroke(path, .hex(0xF8A8C4), s * 0.17)
        b.circle(x + s * 0.44, y - s * 0.44, max(0.8, s * 0.045), ink)
    }

    static func tuft(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle, tone: Int = 0) {
        for (i, d) in [-0.5, -0.2, 0.15, 0.5].enumerated() { b.stroke(shape { p in p.move(to: pt(x + d * h * 0.25, y + 1)); p.addQuadCurve(to: pt(x + d * h * 0.8, y - h * (i % 2 == 0 ? 0.75 : 1)), control: pt(x + d * h * 0.2, y - h * 0.5)) }, [grass.light, grass.main, grass.dark][(i + tone) % 3], style == .pixel ? 2 : 1.4) }
    }

    // MARK: Old files

    /// Muddy and grown over, then nailed shut, then something reaches for it.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0x1A3)
        let shape = plant.shape, L = shape.left, R = shape.right, base = min(64, shape.bottom + 3), flip = r.chance(0.5)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        if growth.wild > 0 { grave(b, side(0.98), base, 44 * popOut(growth.wild * 1.25), Int(plant.seed % 3), style, mound: false) }
        if let path = SnowPainter.lying(SnowPainter.outline(shape, seed: plant.seed, amount: 0.34 * growth.dust)) { b.solid(path, soil, style) }
        for i in 0..<11 { let x = L + (Double(i) + r.next(0.2, 0.8)) * (R - L) / 11, h = r.next(5, 9) * clamp(growth.dust * 2 - r.next(0, 0.9)); if h > 1 { tuft(b, x, shape.edge(x) + 1, h, style, tone: i) } }
        if growth.moss > 0 {   // boards, and mud along the bottom
            for (i, (y, turn)) in [(29.0, -0.16), (44, 0.12), (37, 0.42)].enumerated() {
                let q = popOut(growth.moss * 1.7 - Double(i) * 0.35)
                if q > 0.1 { plank(b, (L + R) / 2 + r.next(-3, 3), min(y, base - 9), (R - L) * 0.86 * q, flip ? -turn : turn, style) }
            }
            for (at, w) in [(0.2, 16.0), (0.7, 20)] { molehill(b, side(at), base + 1, w * easeOut(growth.moss * 1.4), style) }
            for i in 0..<6 { tuft(b, side(0.05 + Double(i) * 0.18), base + 1, 9 * clamp(growth.moss * 1.6 - Double(i % 3) * 0.2), style, tone: i) }
        }
        guard growth.wild > 0 else { return }
        for (i, at) in [0.06, 0.46].enumerated() {   // they don't need much light
            let q = popOut(growth.wild * 1.6 - Double(i) * 0.4), x = side(at), h = (i == 0 ? 25 : 18) * q
            guard h > 4 else { continue }
            ZombiePainter.hand(b, x, base + 1, h, lean: flip ? -0.25 : 0.25, style, seed: i)
            molehill(b, x, base + 2, 19 * q, style)
        }
    }

    /// Clods, splinters and flowers.
    static func burst(_ b: Brush, _ plant: Plant, _ t: Double, _ style: ArtStyle) {
        let q = clamp(t / 0.95), away = 1 - clamp((t - 0.4) / 0.5)
        guard away > 0, t > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0x6A5D)
        b.isolated {
            b.ctx.setAlpha(away)
            for i in 0..<24 {
                let a = r.next(-.pi, 0.3), far = r.next(16, 60) * easeOut(q * 1.2), s = r.next(3, 6.4), turn = r.next(-5, 5) * q, x = 32 + cos(a) * far, y = 40 + sin(a) * far + 50 * q * q
                b.isolated {
                    b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: turn)
                    switch i % 4 {
                    case 0: b.solid(round(0, 0, s * 0.8, s * 0.65), soil, style)
                    case 1: plank(b, 0, 0, s * 2.4, 0, style)
                    case 2: BackdropPainter.leafBlade(b, 0, 0, s * 1.9, 0, style, tone: i % 3)
                    default: BackdropPainter.blossom(b, 0, 0, s, i % 3, style)
                    }
                }
            }
        }
    }

    // MARK: The mole

    private static let fur: Shades = (.hex(0x6D6178), .hex(0x4A4152), .hex(0x24303C)), pink: Shades = (.hex(0xFFD9E6), .hex(0xF8A8C4), .hex(0xF0759C))

    private static func paw(_ b: Brush, _ x: Double, _ y: Double, _ style: ArtStyle, up: Bool = false) {
        b.solid(round(x, y, 4, 3.2), pink, style)
        b.stroke(shape { p in for d in [-2.4, 0, 2.4] { p.move(to: pt(x + d, y)); p.addLine(to: pt(x + d * 1.4 - (up ? 0 : 1), y + (up ? -5 : 3.4))) } }, paint.main, 1.3)
    }

    /// Its neck is at (0,0).
    private static func snout(_ b: Brush, _ style: ArtStyle, blink: Bool, open: Double) {
        if open > 0 { b.oval(-10, 2.6, 3, 2 * open, .hex(0xA81F1C)) }
        b.solid(shape { p in p.move(to: pt(8, 3)); p.addCurve(to: pt(-1, -13), control1: pt(9, -8), control2: pt(6, -13)); p.addCurve(to: pt(-17, -1.6), control1: pt(-8, -13), control2: pt(-12, -5)); p.addCurve(to: pt(8, 3), control1: pt(-13, 5), control2: pt(1, 6)); p.closeSubpath() }, fur, style)
        b.solid(round(-17, -1.6, 3, 2.7), pink, style)
        // Glasses, because moles need them.
        for x in [-8.0, -1] {
            b.circle(x, -5.4, 3.6, .hex(0xFFC933)); b.circle(x, -5.4, 2.7, .hex(0xBEEBFF))
            if blink { b.stroke(shape { p in p.move(to: pt(x - 1.7, -5.2)); p.addLine(to: pt(x + 1.7, -5.2)) }, ink, 1) } else { b.circle(x - 0.5, -5.2, style == .pixel ? 1.4 : 1.1, ink) }
        }
        guard style != .pixel else { return }
        b.stroke(shape { p in for d in [-1.2, 0.2, 1.6] { p.move(to: pt(-13, 0)); p.addLine(to: pt(-19, 1.6 + d * 1.6)) } }, .hex(0xFFFFFF, 0.6), 0.35)
    }

    /// Sits up on (0,0), looking left.
    static func mole(_ b: Brush, _ style: ArtStyle, blink: Bool, chew: Double, look: Double = 0) {
        b.stroke(shape { p in p.move(to: pt(8, 1)); p.addQuadCurve(to: pt(16, -4), control: pt(14, 2)) }, pink.dark, 2)
        b.solid(shape { p in p.move(to: pt(-7, 4)); p.addCurve(to: pt(-4, -17), control1: pt(-12, -4), control2: pt(-9, -13)); p.addLine(to: pt(5, -17)); p.addCurve(to: pt(10, 4), control1: pt(11, -12), control2: pt(14, -4)); p.closeSubpath() }, fur, style)
        b.oval(-1.6, -4, 5.6, 7, fur.light)
        paw(b, -6, 3, style); paw(b, 5, 3, style)
        paw(b, -7.4, -9 + chew * 1.4, style, up: true)
        b.isolated { b.ctx.translateBy(x: 0.6, y: -18 + max(0, chew) * 1.4); b.ctx.rotate(by: look * 0.4); snout(b, style, blink: blink, open: max(0, chew)) }
    }

    static func runningMole(_ b: Brush, _ style: ArtStyle, gathered: Bool) {
        b.stroke(shape { p in p.move(to: pt(14, -6)); p.addQuadCurve(to: pt(23, -10), control: pt(20, gathered ? -4 : -7)) }, pink.dark, 2)
        for (x, dx) in gathered ? [(-6.0, 5.0), (9, -5)] : [(-8.0, -5.0), (11, 5)] { paw(b, x + dx, 1, style) }
        b.solid(shape { p in p.move(to: pt(-13, -3)); p.addCurve(to: pt(1, gathered ? -18 : -15), control1: pt(-13, -12), control2: pt(-7, gathered ? -18 : -15)); p.addCurve(to: pt(17, -3), control1: pt(11, gathered ? -18 : -15), control2: pt(18, -10)); p.addQuadCurve(to: pt(-13, -3), control: pt(2, 3)); p.closeSubpath() }, fur, style)
        b.isolated { b.ctx.translateBy(x: -9, y: -7); snout(b, style, blink: false, open: 0) }
    }
}
