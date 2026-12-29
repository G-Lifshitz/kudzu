import CoreGraphics
import Foundation

/// A dusty sandstone courtyard: crates, sandbags, oil drums, barbed wire, and the cat that lives there.
enum BombsitePainter {
    static let sand: Shades = (.hex(0xEBCB95), .hex(0xCDA068), .hex(0x8F6439))
    static let stone: Shades = (.hex(0xDDBB87), .hex(0xB78B58), .hex(0x7A5433))
    static let wood: Shades = (.hex(0xC4965A), .hex(0x946536), .hex(0x583819))
    static let steel: Shades = (.hex(0xB9C2C8), .hex(0x76828C), .hex(0x3D474F))
    static let rust: Shades = (.hex(0xB85F3C), .hex(0x8A3E26), .hex(0x4B1F15))
    static let olive: Shades = (.hex(0x929A66), .hex(0x636B40), .hex(0x373D22))
    static let sack: Shades = (.hex(0xD9C295), .hex(0xAD9263), .hex(0x6C5837))
    static let ink = CGColor.hex(0x24160F)

    static func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double, round r: Double = 0) -> CGPath {
        let q = min(r, w / 2, h / 2)
        return CGPath(roundedRect: CGRect(x: x, y: y, width: w, height: h), cornerWidth: q, cornerHeight: q, transform: nil)
    }

    // MARK: Things that stand about

    /// Stands on `y`, `s` wide and high. An open one has someone looking out.
    static func crate(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle, tint: Shades = wood, open: Bool = false) {
        guard s > 3 else { return }
        let l = x - s / 2, t = y - s, edge = max(style == .pixel ? 2 : 1, s * 0.14)
        b.solid(box(l, t, s, s, round: s * 0.03), tint, style)
        if open {
            b.fill(box(l + edge, t + edge, s - edge * 2, s - edge * 2), .hex(0x1C120C))
            for d in [-1.0, 1] { b.oval(x + d * s * 0.13, t + s * 0.45, s * 0.07, s * 0.085, .hex(0xC4E06A)); b.oval(x + d * s * 0.13, t + s * 0.45, s * 0.022, s * 0.07, ink) }
            b.fill(box(l + edge, y - s * 0.4, s - edge * 2, s * 0.26), tint.main)
        } else {
            let gap = max(0.5, s * 0.025)
            b.stroke(shape { p in for q in [0.34, 0.5, 0.66] { p.move(to: pt(l + edge, t + s * q)); p.addLine(to: pt(l + s - edge, t + s * q)) } }, tint.dark, gap)
            b.stroke(shape { p in p.move(to: pt(l + edge, y - edge)); p.addLine(to: pt(l + s - edge, t + edge)) }, tint.dark, edge * 1.15)
            b.stroke(shape { p in p.move(to: pt(l + edge, y - edge)); p.addLine(to: pt(l + s - edge, t + edge)) }, tint.light, edge * 0.75)
        }
        // The frame, with a nail in every corner.
        for r in [box(l, t, s, edge), box(l, y - edge, s, edge), box(l, t, edge, s), box(l + s - edge, t, edge, s)] {
            b.fill(r, tint.light); if style != .pixel { b.stroke(r, tint.dark, s * 0.012) }
        }
        guard style != .pixel else { return }
        for dx in [edge / 2, s - edge / 2] { for dy in [edge / 2, s - edge / 2] { b.circle(l + dx, t + dy, max(0.4, s * 0.02), tint.dark) } }
    }

    static func sandbag(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ style: ArtStyle, tone: Int = 0) {
        let h = w * 0.46, c: Shades = tone % 2 == 0 ? sack : (sack.light, .hex(0x9C8257), sack.dark)
        b.solid(shape { p in
            p.move(to: pt(x - w * 0.47, y)); p.addCurve(to: pt(x - w * 0.4, y - h), control1: pt(x - w * 0.56, y - h * 0.3), control2: pt(x - w * 0.52, y - h * 0.9))
            p.addQuadCurve(to: pt(x + w * 0.4, y - h), control: pt(x, y - h * 1.16)); p.addCurve(to: pt(x + w * 0.47, y), control1: pt(x + w * 0.52, y - h * 0.9), control2: pt(x + w * 0.56, y - h * 0.3)); p.closeSubpath()
        }, c, style)
        guard style != .pixel else { return b.fill(box(x - w * 0.42, y - 1.4, w * 0.84, 1.4), sack.dark) }
        b.stroke(shape { p in p.move(to: pt(x - w * 0.32, y - h * 0.84)); p.addLine(to: pt(x - w * 0.32, y - h * 0.16)) }, .hex(0x5B4A2E, 0.6), max(0.4, w * 0.025))
    }

    /// Laid like bricks, `n` in the bottom row.
    static func sandbags(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ n: Int, rows: Int, _ style: ArtStyle) {
        guard w > 2 else { return }
        for row in 0..<rows {
            let many = n - row
            for i in 0..<max(0, many) { sandbag(b, x + (Double(i) - Double(many - 1) / 2) * w * 0.92, y - Double(row) * w * 0.41, w, style, tone: i + row) }
        }
    }

    static func drum(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ c: Shades, _ style: ArtStyle, striped: Bool = false) {
        guard h > 3 else { return }
        let w = h * 0.66, l = x - w / 2, lid = h * 0.09
        b.solid(shape { p in
            p.move(to: pt(l, y - h + lid)); p.addLine(to: pt(l, y - lid)); p.addQuadCurve(to: pt(l + w, y - lid), control: pt(x, y + lid)); p.addLine(to: pt(l + w, y - h + lid)); p.closeSubpath()
        }, c, style)
        if striped { b.fill(box(l, y - h * 0.63, w, h * 0.23), .hex(0xD9A93C)); b.fill(box(l, y - h * 0.56, w, h * 0.09), ink) }
        for q in [0.35, 0.68] { b.stroke(shape { p in p.move(to: pt(l, y - h * q)); p.addQuadCurve(to: pt(l + w, y - h * q), control: pt(x, y - h * q + lid)) }, c.dark, max(0.7, h * 0.045)) }
        b.solid(CGPath(ellipseIn: CGRect(x: l, y: y - h, width: w, height: lid * 2), transform: nil), (c.light, c.light, c.main), style)
        b.oval(x + w * 0.18, y - h + lid, w * 0.1, lid * 0.45, c.dark)
    }

    /// Coils between two points.
    static func wire(_ b: Brush, _ from: CGPoint, _ to: CGPoint, _ r: Double, _ style: ArtStyle) {
        let long = hypot(to.x - from.x, to.y - from.y), n = max(2, Int(long / (r * 1.05)))
        guard r > 0.8, long > 2 else { return }
        let line = style == .pixel ? 1.6 : max(0.55, r * 0.15)
        for i in 0...n {
            let q = Double(i) / Double(n), x = from.x + (to.x - from.x) * q, y = from.y + (to.y - from.y) * q
            b.stroke(CGPath(ellipseIn: CGRect(x: x - r * 0.72, y: y - r, width: r * 1.44, height: r * 2), transform: nil), i % 2 == 0 ? steel.dark : steel.main, line)
            guard style != .pixel || i % 2 == 0 else { continue }
            b.stroke(shape { p in
                for a in [0.7, 2.6, 4.4] {
                    let cx = x + cos(a) * r * 0.72, cy = y + sin(a) * r
                    p.move(to: pt(cx - r * 0.18, cy - r * 0.18)); p.addLine(to: pt(cx + r * 0.18, cy + r * 0.18)); p.move(to: pt(cx + r * 0.18, cy - r * 0.18)); p.addLine(to: pt(cx - r * 0.18, cy + r * 0.18))
                }
            }, steel.light, line * 0.9)
        }
    }

    static func bulletHole(_ b: Brush, _ x: Double, _ y: Double, _ r: Double, _ style: ArtStyle) {
        guard r > 0.4 else { return }
        if style != .pixel {
            b.stroke(shape { p in for i in 0..<6 { let a = Double(i) * 1.05 + x; p.move(to: pt(x, y)); p.addLine(to: pt(x + cos(a) * r * 2.1, y + sin(a) * r * 2.1)) } }, .rgb(30, 22, 16, 0.55), 0.5)
            b.circle(x, y, r * 1.35, .rgb(232, 226, 214, 0.85))
        }
        b.circle(x, y, style == .pixel ? max(1.2, r) : r, .hex(0x17110D))
    }

    /// A dry bush in an old tin.
    static func bush(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle, seed: UInt32) {
        var r = SeededRandom(seed)
        let pot = h * 0.3
        for i in 0..<9 {
            let q = Double(i) / 8 * 2 - 1, tip = pt(x + q * h * 0.5 + r.next(-2, 2), y - h * (1 - abs(q) * 0.42) * r.next(0.86, 1)), root = pt(x + q * pot * 0.3, y - pot * 0.8)
            let half: Double = (root.y + tip.y) / 2   // on its own: older Swift can't work out the slash in there
            b.stroke(shape { p in p.move(to: root); p.addQuadCurve(to: tip, control: pt(root.x + q * 2, half)) }, .hex(0x6B5A35), style == .pixel ? 1.6 : 1)
            for k in 1...5 {
                let t = 0.3 + Double(k) * 0.14, cx = root.x + (tip.x - root.x) * t, cy = root.y + (tip.y - root.y) * t
                b.oval(cx + (k % 2 == 0 ? 1.8 : -1.8), cy, h * 0.055, h * 0.03, [CGColor.hex(0x7F8B4C), .hex(0x9CA45C), .hex(0x5C6B3A)][(i + k) % 3])
            }
        }
        b.solid(shape { p in p.move(to: pt(x - pot * 0.55, y - pot)); p.addLine(to: pt(x + pot * 0.55, y - pot)); p.addLine(to: pt(x + pot * 0.44, y)); p.addLine(to: pt(x - pot * 0.44, y)); p.closeSubpath() }, rust, style)
    }

    /// A gateway in a broken wall. `w` wide, standing on `y`.
    static func arch(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ style: ArtStyle) {
        let l = x - w / 2, r = x + w / 2, half = w * 0.21, spring = y - h * 0.42
        let wall = CGMutablePath()
        wall.addLines(between: [pt(l, y), pt(l, y - h * 0.62), pt(l + w * 0.08, y - h * 0.62), pt(l + w * 0.08, y - h * 0.72), pt(l + w * 0.2, y - h * 0.72), pt(l + w * 0.2, y - h * 0.94),
                                pt(l + w * 0.3, y - h * 0.94), pt(l + w * 0.3, y - h), pt(l + w * 0.72, y - h), pt(l + w * 0.72, y - h * 0.94), pt(l + w * 0.82, y - h * 0.94), pt(l + w * 0.82, y - h * 0.8),
                                pt(l + w * 0.9, y - h * 0.76), pt(r, y - h * 0.52), pt(r, y), pt(x + half, y), pt(x + half, spring)])
        wall.addArc(center: pt(x, spring), radius: half, startAngle: 0, endAngle: .pi, clockwise: true)
        wall.addLine(to: pt(x - half, y)); wall.closeSubpath()
        // What's through it is in the shade.
        b.fill(box(x - half - 1, spring - half - 1, half * 2 + 2, y - spring + half + 1), .hex(0x4E3524))
        b.fill(box(x - half * 0.5, y - h * 0.3, half * 1.5, h * 0.3), .hex(0x6E4C31))
        b.solid(wall, stone, style)
        b.isolated {
            b.ctx.addPath(wall); b.ctx.clip()
            var q = SeededRandom(31)
            let course = h * 0.105
            for row in 0..<10 {
                let top = y - Double(row + 1) * course
                b.fill(box(l, top, w, style == .pixel ? 2 : 1), .hex(0x7A5433, style == .pixel ? 1 : 0.5))
                var at = l + (row % 2 == 0 ? 0 : -w * 0.06)
                while at < r {
                    let long = w * q.next(0.1, 0.16)
                    if q.chance(0.35) { b.fill(box(at, top, long, course), q.chance(0.5) ? .hex(0xF0D3A0, 0.3) : .hex(0x7A5433, 0.24)) }
                    if style != .pixel { b.fill(box(at, top, 1, course), .hex(0x7A5433, 0.5)) }
                    at += long
                }
            }
        }
        // Wedge stones round the opening.
        for i in 0..<9 {
            let a = Double.pi * (1 + (Double(i) + 0.5) / 9)
            b.isolated {
                b.ctx.translateBy(x: x + cos(a) * half * 1.16, y: spring + sin(a) * half * 1.16); b.ctx.rotate(by: a + .pi / 2)
                let k = half * 0.42
                b.solid(box(-k / 2, -k * 0.55, k, k * 1.1), i % 2 == 0 ? (sand.light, sand.light, sand.main) : sand, style)
            }
        }
        // An awning off to one side, faded by the sun.
        let ax = l + w * 0.03, aw = w * 0.23, ay = y - h * 0.46
        for i in 0..<5 {
            let q = aw / 5, x0 = ax + Double(i) * q
            b.fill(shape { p in p.move(to: pt(x0 + 2, ay)); p.addLine(to: pt(x0 + q + 2, ay)); p.addLine(to: pt(x0 + q - 1, ay + h * 0.12)); p.addQuadCurve(to: pt(x0 - 1, ay + h * 0.12), control: pt(x0 + q / 2 - 1, ay + h * 0.155)); p.closeSubpath() }, i % 2 == 0 ? .hex(0x3F5B66) : .hex(0xD8C6A2))
        }
    }

    /// Drawn round (0,0), 13 in radius.
    static func tire(_ b: Brush, _ style: ArtStyle) {
        b.solid(CGPath(ellipseIn: CGRect(x: -13, y: -13, width: 26, height: 26), transform: nil), (.hex(0x59606A), .hex(0x30363E), .hex(0x15181D)), style)
        for i in 0..<12 { let a = Double(i) * .pi / 6; b.stroke(shape { p in p.move(to: pt(cos(a) * 10.4, sin(a) * 10.4)); p.addLine(to: pt(cos(a) * 12.4, sin(a) * 12.4)) }, .hex(0x15181D), 1.3) }
        b.solid(CGPath(ellipseIn: CGRect(x: -7, y: -7, width: 14, height: 14), transform: nil), steel, style)
        for i in 0..<5 { let a = Double(i) * 2 * .pi / 5; b.circle(cos(a) * 4.4, sin(a) * 4.4, 1.2, .hex(0x24303C)) }
        b.circle(0, 0, 1.8, .hex(0x24303C))
    }

    /// Something to eat for the cat.
    static func tin(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        b.solid(box(x - s / 2, y - s * 0.5, s, s * 0.5, round: s * 0.08), steel, style)
        b.fill(box(x - s / 2, y - s * 0.38, s, s * 0.24), .hex(0xC9582F))
        b.oval(x, y - s * 0.5, s * 0.5, s * 0.13, .hex(0xE0A070))
        b.solid(shape { p in p.move(to: pt(x + s * 0.1, y - s * 0.52)); p.addQuadCurve(to: pt(x + s * 0.42, y - s * 0.95), control: pt(x + s * 0.4, y - s * 0.6)); p.addLine(to: pt(x + s * 0.12, y - s * 0.98)); p.addQuadCurve(to: pt(x - s * 0.12, y - s * 0.56), control: pt(x + s * 0.1, y - s * 0.7)); p.closeSubpath() }, (steel.light, steel.light, steel.main), style)
    }

    static func casing(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ angle: Double, _ style: ArtStyle) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: angle)
            b.solid(box(-s / 2, -s * 0.17, s, s * 0.34, round: s * 0.06), (.hex(0xFFE08A), .hex(0xD9A04A), .hex(0x8A5A22)), style)
            b.fill(box(-s / 2, -s * 0.21, s * 0.14, s * 0.42), .hex(0x8A5A22)); b.oval(s / 2, 0, s * 0.06, s * 0.13, ink)
        }
    }

    // MARK: Old files

    /// Dust and bullet holes, then sandbags and wire, then crates with someone inside.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0xB0B5)
        let shape = plant.shape, L = shape.left, R = shape.right, base = min(64, shape.bottom + 3), flip = r.chance(0.5)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        let lines = SnowPainter.outline(shape, seed: plant.seed, amount: 0.3 * growth.dust)
        if let path = SnowPainter.lying(lines) { b.solid(path, sand, style) }
        for i in 0..<6 {
            let x = side(0.14 + Double(i) * 0.145 + r.next(-0.04, 0.04)), top = shape.edge(x) + 8, y = r.next(top, max(top + 1, base - 14)), late = Double(i) / 9
            bulletHole(b, x, y, r.next(1.3, 2.1) * clamp((growth.dust - late) * 2.4), style)
        }
        if growth.wild > 0 {
            let q = popOut(growth.wild * 1.25)
            crate(b, side(0.99), base, 25 * q, style, tint: (.hex(0xA99A62), .hex(0x74683C), .hex(0x403920)))
            crate(b, side(0.02), base, 34 * q, style, open: growth.wild > 0.3)
            if growth.wild > 0.45 { crate(b, side(0.05), base - 34 * q, 21 * popOut(growth.wild * 1.6 - 0.4), style) }
        }
        if growth.moss > 0 {
            let q = easeOut(growth.moss * 1.2), y = base - 17
            wire(b, pt(side(0.2), y + 2), pt(side(0.2) + (side(0.97) - side(0.2)) * q, y - 5), 5.4 * q, style)
            sandbags(b, side(0.58), base + 2, 17 * q, 3, rows: growth.moss > 0.6 ? 2 : 1, style)
            if growth.wild > 0 { drum(b, side(0.78), base + 2, 21 * popOut(growth.wild * 1.2), rust, style, striped: true) }
        }
    }

    /// The dust flies when a file is dealt with, and planks and casings with it.
    static func burst(_ b: Brush, _ plant: Plant, _ t: Double, _ style: ArtStyle) {
        let q = clamp(t / 0.95), away = 1 - clamp((t - 0.35) / 0.55)
        guard away > 0, t > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0x7E11)
        for i in 0..<14 {
            let a = r.next(0, 2 * .pi), far = r.next(14, 44) * easeOut(q), size = r.next(5, 10) * (0.35 + easeOut(q) * 0.9)
            let x = 32 + cos(a) * far, y = 36 + sin(a) * far * 0.8 - 12 * q
            b.circle(x, y, size, i % 3 == 0 ? .rgb(243, 224, 188, 0.75 * away) : i % 3 == 1 ? .rgb(214, 178, 126, 0.7 * away) : .rgb(170, 134, 92, 0.6 * away))
        }
        b.isolated {
            b.ctx.setAlpha(away)
            for i in 0..<11 {
                let a = r.next(-.pi, 0), far = r.next(26, 62) * easeOut(q * 1.2), x = 32 + cos(a) * far, y = 40 + sin(a) * far + 46 * q * q, turn = r.next(-6, 6) * q
                if i % 2 == 0 { casing(b, x, y, 6, turn, style) } else {
                    b.isolated { b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: turn); b.solid(box(-5, -1.5, 10, 3), wood, style) }
                }
            }
        }
    }

    // MARK: The cat

    private static let coat: Shades = (.hex(0xC0AE97), .hex(0x857361), .hex(0x4A3E35))
    private static let mark = CGColor.hex(0x3F342D), cream = CGColor.hex(0xF1E3CC)

    private static func face(_ b: Brush, _ style: ArtStyle, blink: Bool, _ open: Double) {
        // One ear has seen a fight.
        for (x, bitten) in [(-5.0, false), (3.4, true)] {
            b.solid(shape { p in
                p.move(to: pt(x - 3.4, -4)); p.addLine(to: pt(x - 1.6, -12.6))
                if bitten { p.addLine(to: pt(x + 0.6, -9)); p.addLine(to: pt(x + 1.8, -10)) }
                p.addLine(to: pt(x + 3.6, -4)); p.closeSubpath()
            }, coat, style)
        }
        b.solid(CGPath(ellipseIn: CGRect(x: -9.4, y: -8, width: 17, height: 14.4), transform: nil), coat, style)
        b.stroke(shape { p in for x in [-3.6, -1, 1.6] { p.move(to: pt(x, -7)); p.addLine(to: pt(x, -4.4)) } }, mark, style == .pixel ? 1.6 : 1)
        b.oval(-4.6, 2.6, 4, 2.8, cream)
        for x in [-6.0, 0.2] {
            if blink { b.stroke(shape { p in p.move(to: pt(x - 1.7, -1)); p.addQuadCurve(to: pt(x + 1.7, -1), control: pt(x, 0.6)) }, ink, 0.9) }
            else { b.oval(x, -1.2, 2.1, 2.3, .hex(0xC4E06A)); b.oval(x - 0.2, -1.2, style == .pixel ? 1.1 : 0.7, 2, ink) }
        }
        b.fill(shape { p in p.move(to: pt(-5.8, 1.1)); p.addLine(to: pt(-3.6, 1.1)); p.addLine(to: pt(-4.7, 2.4)); p.closeSubpath() }, .hex(0xB5583A))
        if open > 0 { b.oval(-4.7, 4, 1.6, 1.4 * open, .hex(0x6B1F1C)) }
        guard style != .pixel else { return }
        b.stroke(shape { p in for d in [-0.6, 0.5, 1.6] { p.move(to: pt(-7.4, 2.2)); p.addLine(to: pt(-13.4, 1.4 + d * 1.6)); p.move(to: pt(-1.6, 2.4)); p.addLine(to: pt(5, 1.6 + d * 1.6)) } }, .hex(0xFFFFFF, 0.7), 0.35)
    }

    private static func stripes(_ b: Brush, _ list: [(Double, Double, Double)], _ style: ArtStyle) {
        b.stroke(shape { p in for (x, y, h) in list { p.move(to: pt(x, y)); p.addQuadCurve(to: pt(x + 1.4, y + h), control: pt(x + 2.4, y + h * 0.5)) } }, mark, style == .pixel ? 1.8 : 1.4)
    }

    /// Sits on (0,0), looking left.
    static func cat(_ b: Brush, _ style: ArtStyle, blink: Bool, chew: Double, look: Double = 0, flick: Double = 0) {
        b.isolated {
            b.ctx.translateBy(x: 6, y: 3); b.ctx.rotate(by: flick)
            let tail = shape { p in p.move(to: .zero); p.addCurve(to: pt(15, -17), control1: pt(14, 2), control2: pt(17, -7)); p.addQuadCurve(to: pt(11, -22), control: pt(14.6, -21)) }
            b.stroke(tail, coat.dark, 5); b.stroke(tail, coat.main, 3.6)
            b.stroke(shape { p in p.move(to: pt(14.4, -18.4)); p.addQuadCurve(to: pt(11, -22), control: pt(14, -21)) }, mark, 3.8)
        }
        b.solid(shape { p in
            p.move(to: pt(-7, 5)); p.addCurve(to: pt(-4, -17), control1: pt(-9, -5), control2: pt(-7, -11)); p.addLine(to: pt(4, -17))
            p.addCurve(to: pt(10, 5), control1: pt(9, -11), control2: pt(13, -3)); p.closeSubpath()
        }, coat, style)
        b.oval(-3.4, -7, 3.2, 7.5, cream)
        stripes(b, [(3.6, -13, 5), (5.8, -8, 5), (6.6, -3, 5)], style)
        for x in [-5.4, -0.8] { b.oval(x, 4, 2.7, 1.9, cream) }
        b.isolated { b.ctx.translateBy(x: -1.6 - abs(min(0, chew)) * 1.2, y: -19 + chew * 1.6); b.ctx.rotate(by: look * 0.42 - max(0, chew) * 0.16); face(b, style, blink: blink, max(0, chew)) }
    }

    static func runningCat(_ b: Brush, _ style: ArtStyle, gathered: Bool) {
        let tail = shape { p in p.move(to: pt(12, -10)); p.addCurve(to: pt(29, gathered ? -21 : -15), control1: pt(19, -9), control2: pt(23, gathered ? -22 : -10)) }
        b.stroke(tail, coat.dark, 4.6); b.stroke(tail, coat.main, 3.2)
        for (x, dx, far) in gathered ? [(-8.0, 6.0, true), (9, -7, true), (-7, 3, false), (10, -3, false)] : [(-8.0, -6.0, true), (9, 7, true), (-7, -9, false), (10, 10, false)] {
            b.stroke(shape { p in p.move(to: pt(x, -6)); p.addQuadCurve(to: pt(x + dx, 3.6), control: pt(x + dx * 0.2, 0)) }, far ? coat.dark : coat.main, 3.2)
        }
        b.solid(shape { p in
            p.move(to: pt(-14, -9)); p.addCurve(to: pt(14, -9), control1: pt(-8, -16), control2: pt(8, gathered ? -19 : -14)); p.addCurve(to: pt(-14, -9), control1: pt(14, 0), control2: pt(-11, 0)); p.closeSubpath()
        }, coat, style)
        b.oval(-2, -3.2, 8.5, 1.7, cream); stripes(b, [(-2, -12.6, 5), (3, -13, 5.4), (8, -12, 5)], style)
        b.isolated { b.ctx.translateBy(x: -14, y: -13); face(b, style, blink: false, 0) }
    }
}
