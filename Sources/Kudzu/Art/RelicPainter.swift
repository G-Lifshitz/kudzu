import CoreGraphics
import Foundation

/// Draws what cleared files leave behind: old stones, bones and ruins.
enum RelicPainter {
    static let size = CGSize(width: 96, height: 88)
    private static let ink = CGColor.hex(0x1B1614)
    private static let wood: Shades = (.hex(0x9C7B58), .hex(0x6E5138), .hex(0x3F2C1E))
    private static let bone: Shades = (.hex(0xF4EBD6), .hex(0xD8C9A8), .hex(0x94836A))
    private static let steel: Shades = (.hex(0xD5DEE4), .hex(0x8D9AA5), .hex(0x4C5862))
    private static let rust: Shades = (.hex(0xB9703F), .hex(0x864626), .hex(0x4C2617))

    private static func stone(_ scene: Scene) -> Shades {
        switch scene {
        case .jungle: return (.hex(0x9AA58B), .hex(0x687560), .hex(0x37423A))
        case .forest: return (.hex(0x98A3A0), .hex(0x66726F), .hex(0x353F40))
        case .desert: return (.hex(0xDDA873), .hex(0xB1764A), .hex(0x6E4029))
        case .ocean: return (.hex(0x7FA3A8), .hex(0x4C7480), .hex(0x213F50))
        case .snow: return (.hex(0xA4B6C6), .hex(0x6D8298), .hex(0x3A4A5F))
        case .spring: return (.hex(0xA8AC9C), .hex(0x757B6C), .hex(0x40463C))
        case .summer: return (.hex(0xC9B796), .hex(0x978464), .hex(0x5B4B38))
        case .autumn: return (.hex(0xA39384), .hex(0x72645A), .hex(0x3D3431))
        case .bombsite: return (.hex(0xC9A878), .hex(0x967149), .hex(0x563C26))
        case .blocks: return (.hex(0x9AA2AE), .hex(0x6A7382), .hex(0x3A3F4C))
        case .lawn: return (.hex(0xAEB6BC), .hex(0x7A8490), .hex(0x444B58))
        }
    }
    /// What has grown, or fallen, on top.
    private static func cover(_ scene: Scene) -> (CGColor, CGColor) {
        switch scene {
        case .jungle, .forest, .spring, .lawn: return (.hex(0x5C8A3A), .hex(0x35602F))
        case .desert: return (.hex(0xE8C48A), .hex(0xC99A5E))
        case .ocean: return (.hex(0x3D9C82), .hex(0x1F6560))
        case .snow: return (.hex(0xFFFFFF), .hex(0xC4DBEE))
        case .summer: return (.hex(0x8E9C4A), .hex(0x5F6E33))
        case .autumn: return (.hex(0xB5642A), .hex(0x7A3A1C))
        case .bombsite: return (.hex(0x8C8F55), .hex(0x5F6338))
        case .blocks: return (.hex(0x4B9384), .hex(0x2F6B63))
        }
    }
    private static func light(_ scene: Scene) -> CGColor {
        switch scene {
        case .desert, .summer, .autumn, .bombsite: return .hex(0xFFB03B)
        case .ocean, .snow: return .hex(0x6FE3FF)
        case .blocks, .lawn: return .hex(0xD9F27A)
        default: return .hex(0x7CF2B0)
        }
    }

    /// Stands in the middle of the bottom edge.
    static func picture(_ rank: Relic.Rank, _ scene: Scene, seed: UInt32, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: size.width, height: size.height, origin: 0, style: style, scale: scale, colors: PixelArt.colors(scene)) { b in
            var r = SeededRandom(seed)
            b.ctx.translateBy(x: size.width / 2, y: size.height - 4)
            if r.chance(0.5) { b.ctx.scaleBy(x: -1, y: 1) }
            switch rank {
            case .cairn: cairn(b, scene, &r, style)
            case .standingStone: standingStone(b, scene, &r, style)
            case .remains: remains(b, scene, &r, style)
            case .gate: gate(b, scene, &r, style)
            }
        }
    }

    // MARK: Parts

    private static func darker(_ c: Shades) -> Shades {
        func mix(_ a: CGColor, _ q: Double) -> CGColor {
            let v = (a.components ?? []).map { Double($0) * 255 * q }
            return v.count > 2 ? .rgb(v[0], v[1], v[2]) : a
        }
        return (mix(c.light, 0.82), mix(c.main, 0.8), mix(c.dark, 0.85))
    }

    /// A rough block: corners knocked about a little.
    private static func block(_ r: inout SeededRandom, _ x: Double, _ y: Double, _ w: Double, _ h: Double, rough: Double = 1.6, narrow: Double = 0) -> CGPath {
        let corners = [(-0.5, 0.0), (-0.5 + narrow, -0.55), (-0.38 + narrow, -1), (0.36 - narrow, -1), (0.5 - narrow, -0.6), (0.5, 0)]
        var list: [CGPoint] = []
        for (cx, cy) in corners {
            let dx = r.next(-rough, rough), dy = cy == 0 ? 0 : r.next(-rough, rough)
            list.append(pt(x + cx * w + dx, y + cy * h + dy))
        }
        return shape { p in for (i, q) in list.enumerated() { p.begin(i == 0, q) }; p.closeSubpath() }
    }

    private static func crack(_ b: Brush, _ c: Shades, _ points: [(Double, Double)], _ width: Double = 1.1) {
        b.stroke(shape { p in for (i, q) in points.enumerated() { p.begin(i == 0, pt(q.0, q.1)) } }, c.dark, width)
    }

    /// Lies along the top, hanging over in places.
    private static func grown(_ b: Brush, _ scene: Scene, _ r: inout SeededRandom, _ x: Double, _ y: Double, _ w: Double, _ hang: Double) {
        let (top, under) = cover(scene), n = max(3, Int(w / 4))
        for (color, more) in [(under, 1.6), (top, 0.0)] {
            for i in 0..<n {
                let q = (Double(i) + 0.5) / Double(n) - 0.5
                b.oval(x + q * w, y + abs(q) * 2 + more * 0.6, w / Double(n) * 0.85, 2.1 + (more > 0 ? r.next(0, hang) : 0), color)
            }
        }
    }

    private static func tufts(_ b: Brush, _ scene: Scene, _ r: inout SeededRandom, _ reach: Double) {
        let (a, c) = cover(scene)
        for d in [-1.0, 1] {
            for i in 0..<4 {
                let x = d * reach + Double(i - 2) * 2.4, h = r.next(5, 12), lean = r.next(-4, 4)
                b.stroke(shape { p in p.move(to: pt(x, 1)); p.addQuadCurve(to: pt(x + lean, -h), control: pt(x, -h * 0.6)) }, i % 2 == 0 ? a : c, 1.5)
            }
        }
    }

    /// Made up, so they don't mean anything to anyone. Each is 14 high and stands on (0,0).
    private static func sign(_ which: Int, _ p: CGMutablePath) {
        switch which {
        case 0:   // a spiral
            for i in 0...30 { let q = Double(i) / 30, a = q * 11, r = 0.8 + q * 5.8; p.begin(i == 0, pt(cos(a) * r, -7 + sin(a) * r)) }
        case 1:   // the sun
            p.addEllipse(in: CGRect(x: -3, y: -10, width: 6, height: 6))
            for i in 0..<8 { let a = Double(i) * .pi / 4; p.move(to: pt(cos(a) * 5.2, -7 + sin(a) * 5.2)); p.addLine(to: pt(cos(a) * 7, -7 + sin(a) * 7)) }
        case 2:   // water
            for y in [-11.5, -7, -2.5] { p.move(to: pt(-6, y)); p.addCurve(to: pt(6, y), control1: pt(-2, y - 5), control2: pt(2, y + 5)) }
        case 3:   // mountains under a moon
            p.move(to: pt(-7, -1)); p.addLine(to: pt(-2.4, -8)); p.addLine(to: pt(0.4, -4.4)); p.addLine(to: pt(3, -7)); p.addLine(to: pt(7, -1))
            p.move(to: pt(5, -12.4)); p.addArc(center: pt(3.6, -12.4), radius: 1.4, startAngle: 0, endAngle: 6.28, clockwise: false)
        default:   // an eye
            p.move(to: pt(-7, -7)); p.addQuadCurve(to: pt(7, -7), control: pt(0, -15)); p.addQuadCurve(to: pt(-7, -7), control: pt(0, 1))
            p.move(to: pt(1.6, -7)); p.addArc(center: pt(0, -7), radius: 1.6, startAngle: 0, endAngle: 6.28, clockwise: false)
        }
    }
    private static func carving(_ b: Brush, _ scene: Scene, _ which: Int, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        let path = CGMutablePath(), raw = CGMutablePath()
        sign(which, raw)
        path.addPath(raw, transform: CGAffineTransform(translationX: x, y: y).scaledBy(x: s, y: s))
        if style != .pixel { b.isolated { b.ctx.setAlpha(0.22); b.stroke(path, light(scene), 4 * s) } }
        b.stroke(path, light(scene), 1.5 * s)
    }

    // MARK: Things

    private static func cairn(_ b: Brush, _ scene: Scene, _ r: inout SeededRandom, _ style: ArtStyle) {
        let c = stone(scene), other = darker(c)
        var y = 1.0, w = r.next(27, 32)
        for i in 0..<4 {
            let h = [9.5, 8, 7, 5.5][i], x = r.next(-1.8, 1.8)
            b.solid(CGPath(roundedRect: CGRect(x: x - w / 2, y: y - h, width: w, height: h), cornerWidth: h * 0.46, cornerHeight: h * 0.46, transform: nil), i == 1 ? other : c, style)
            y -= h - 0.8; w *= r.next(0.68, 0.8)
        }
        grown(b, scene, &r, -8, -8.4, 11, 2)
        tufts(b, scene, &r, 15)
    }

    private static func standingStone(_ b: Brush, _ scene: Scene, _ r: inout SeededRandom, _ style: ArtStyle) {
        let c = stone(scene), h = r.next(44, 54), w = r.next(23, 28), which = Int(r.next(0, 5)), second = (which + Int(r.next(1, 5))) % 5
        b.isolated {
            b.ctx.rotate(by: r.next(-0.1, 0.1))
            b.solid(block(&r, 0, 3, w, h, narrow: 0.07), c, style)
            crack(b, c, [(w * 0.3, -h * 0.9), (w * 0.12, -h * 0.76), (w * 0.24, -h * 0.66)])
            carving(b, scene, which, 0, -h * 0.52, 0.9, style); carving(b, scene, second, 0, -h * 0.16, 0.9, style)
            grown(b, scene, &r, -w * 0.08, -h + 3.4, w * 0.62, 5)
        }
        tufts(b, scene, &r, w * 0.5)
    }

    private static func gate(_ b: Brush, _ scene: Scene, _ r: inout SeededRandom, _ style: ArtStyle) {
        let c = stone(scene), dim = darker(c)
        for d in [-1.0, 1] {
            var y = 2.0
            for i in 0..<3 {
                let h = [20.0, 18, 17][i], w = [21.0, 18, 17][i]
                b.solid(block(&r, d * 23, y, w, h, rough: 1), i == 1 ? dim : c, style); y -= h - 0.6
            }
        }
        b.solid(block(&r, 0, -50, 78, 15, rough: 1.4, narrow: 0.02), c, style)
        b.solid(block(&r, 2, -63, 46, 9, rough: 1.4, narrow: 0.05), dim, style)
        let first = Int(r.next(0, 5))
        for (i, x) in [-16.0, 0, 16].enumerated() { carving(b, scene, (first + i * 2) % 5, x, -52.6, 0.7, style) }
        crack(b, c, [(25, -64), (21, -58), (26, -53)]); crack(b, c, [(-27, -38), (-22, -30), (-26, -24)])
        grown(b, scene, &r, -3, -71, 34, 4); grown(b, scene, &r, -31, -64, 14, 5); grown(b, scene, &r, 32, -64, 11, 4)
        // Vines, or whatever hangs down here.
        let (a, dark) = cover(scene)
        for (x, long) in [(-34.0, 38.0), (-29, 20), (30, 17), (34, 32)] {
            let l = long * r.next(0.7, 1.1)
            b.stroke(shape { p in p.move(to: pt(x, -62)); p.addQuadCurve(to: pt(x + r.next(-3, 3), -62 + l), control: pt(x + 3, -62 + l * 0.5)) }, dark, 1.6)
            guard scene != .snow else { continue }
            for k in 1...3 { b.oval(x + (k % 2 == 0 ? 2.2 : -1), -62 + l * Double(k) / 3, 2.6, 1.9, a) }
        }
        tufts(b, scene, &r, 34)
    }

    private static func remains(_ b: Brush, _ scene: Scene, _ r: inout SeededRandom, _ style: ArtStyle) {
        let c = stone(scene)
        func solid(_ s: Shades, _ make: (CGMutablePath) -> Void) { b.solid(shape { p in make(p); p.closeSubpath() }, s, style) }
        switch scene {
        case .jungle:   // a carved head, half sunk
            solid(c) { p in
                p.move(to: pt(-21, 3)); p.addLine(to: pt(-23, -26)); p.addLine(to: pt(-17, -48)); p.addLine(to: pt(15, -51)); p.addLine(to: pt(21, -28)); p.addLine(to: pt(19, 3))
            }
            solid(darker(c)) { p in p.move(to: pt(-22, -31)); p.addLine(to: pt(-19, -38)); p.addLine(to: pt(18, -39)); p.addLine(to: pt(20, -32)) }
            for d in [-1.0, 1] { solid((ink, ink, ink)) { p in p.move(to: pt(d * 4, -30)); p.addLine(to: pt(d * 15, -30)); p.addLine(to: pt(d * 13, -24)); p.addLine(to: pt(d * 5, -25)) }; b.circle(d * 9, -27.4, 1.6, light(scene)) }
            solid(c) { p in p.move(to: pt(-3, -31)); p.addLine(to: pt(3, -31)); p.addLine(to: pt(6, -15)); p.addLine(to: pt(-6, -15)) }
            b.fill(CGPath(rect: CGRect(x: -11, y: -10, width: 22, height: 4), transform: nil), ink)
            crack(b, c, [(13, -50), (9, -42), (14, -36)]); grown(b, scene, &r, -3, -49, 30, 7); tufts(b, scene, &r, 21)
        case .forest:   // an axe left in a stump
            solid(wood) { p in
                p.move(to: pt(-25, 3)); p.addQuadCurve(to: pt(-15, -9), control: pt(-17, 0)); p.addLine(to: pt(-15, -25)); p.addLine(to: pt(15, -25)); p.addLine(to: pt(15, -9)); p.addQuadCurve(to: pt(26, 3), control: pt(17, 0))
            }
            b.solid(CGPath(ellipseIn: CGRect(x: -15, y: -30, width: 30, height: 10), transform: nil), (.hex(0xD9B27C), .hex(0xB88A56), .hex(0x8A6239)), style)
            b.stroke(CGPath(ellipseIn: CGRect(x: -9, y: -28, width: 18, height: 6), transform: nil), wood.main, 1)
            for x in [-8.0, 1, 9] { crack(b, wood, [(x, -18), (x - 1, -8), (x + 1, 0)], 1.4) }
            b.isolated {
                b.ctx.translateBy(x: 2, y: -26); b.ctx.rotate(by: 0.6)
                b.stroke(shape { p in p.move(to: pt(0, 0)); p.addLine(to: pt(2, -44)) }, wood.dark, 5.4); b.stroke(shape { p in p.move(to: pt(0, 0)); p.addLine(to: pt(2, -44)) }, .hex(0xA9764A), 3.4)
                solid(steel) { p in p.move(to: pt(4, -8)); p.addLine(to: pt(-7, -9)); p.addQuadCurve(to: pt(-13, 5), control: pt(-13, -4)); p.addLine(to: pt(4, 0)) }
            }
            grown(b, scene, &r, -13, -8, 12, 4); tufts(b, scene, &r, 22)
        case .desert:   // a longhorn's skull
            for d in [-1.0, 1] {
                b.stroke(shape { p in p.move(to: pt(d * 8, -31)); p.addCurve(to: pt(d * 36, -52), control1: pt(d * 24, -29), control2: pt(d * 36, -36)) }, bone.dark, 6.6)
                b.stroke(shape { p in p.move(to: pt(d * 8, -31.6)); p.addCurve(to: pt(d * 36, -52), control1: pt(d * 24, -30), control2: pt(d * 35, -37)) }, bone.main, 4.4)
                b.stroke(shape { p in p.move(to: pt(d * 34.4, -44)); p.addLine(to: pt(d * 36, -52)) }, ink, 3.4)
            }
            solid(bone) { p in p.move(to: pt(-13, -37)); p.addLine(to: pt(13, -37)); p.addLine(to: pt(12, -22)); p.addLine(to: pt(7, -2)); p.addLine(to: pt(-7, -2)); p.addLine(to: pt(-12, -22)) }
            for d in [-1.0, 1] { b.oval(d * 7.4, -25, 3.4, 4.2, ink); b.oval(d * 2.6, -7, 1.3, 2.8, ink) }
            crack(b, bone, [(1, -37), (-2, -30), (1.6, -25)]); grown(b, scene, &r, 0, 1, 40, 1)
        case .ocean:   // a rusty anchor
            b.isolated {
                b.ctx.rotate(by: 0.24)
                b.stroke(CGPath(ellipseIn: CGRect(x: -6, y: -66, width: 12, height: 12), transform: nil), rust.main, 3.4)
                solid(rust) { p in p.move(to: pt(-3.4, -54)); p.addLine(to: pt(3.4, -54)); p.addLine(to: pt(4.4, -2)); p.addLine(to: pt(-4.4, -2)) }
                solid(rust) { p in p.move(to: pt(-16, -48)); p.addLine(to: pt(16, -48)); p.addLine(to: pt(16, -43)); p.addLine(to: pt(-16, -43)) }
                b.stroke(shape { p in p.move(to: pt(-25, -19)); p.addQuadCurve(to: pt(25, -19), control: pt(0, 13)) }, rust.dark, 8.6)
                b.stroke(shape { p in p.move(to: pt(-25, -20)); p.addQuadCurve(to: pt(25, -20), control: pt(0, 11)) }, rust.main, 5.6)
                for d in [-1.0, 1] { solid(rust) { p in p.move(to: pt(d * 28, -31)); p.addLine(to: pt(d * 31, -14)); p.addLine(to: pt(d * 17, -18)) } }
                for (x, y) in [(-1.0, -36.0), (2, -24), (-12, -6)] { b.circle(x, y, 1.8, rust.light) }
            }
            for x in [-20.0, -14, 17] { b.stroke(shape { p in p.move(to: pt(x, 3)); p.addCurve(to: pt(x + 3, -28), control1: pt(x + 7, -8), control2: pt(x - 6, -18)) }, cover(scene).0, 2.6) }
        case .snow:   // a mammoth's tusks
            solid(c) { p in p.move(to: pt(-22, 3)); p.addLine(to: pt(-14, -17)); p.addLine(to: pt(2, -23)); p.addLine(to: pt(16, -15)); p.addLine(to: pt(23, 3)) }
            for (d, tall) in [(-1.0, 1.0), (1, 0.86)] {
                func tusk(_ grow: Double) -> CGPath {
                    shape { p in p.move(to: pt(d * (5 - grow), 0)); p.addCurve(to: pt(d * 18, -66 * tall - grow), control1: pt(d * (31 + grow), -8), control2: pt(d * (40 + grow), -44))
                        p.addCurve(to: pt(d * (16 + grow), 0), control1: pt(d * (30 - grow), -40), control2: pt(d * (24 - grow), -14)) }
                }
                solid(bone) { $0.addPath(tusk(0)) }
                for t in [-12.0, -20, -28] { crack(b, bone, [(d * 20, t * tall), (d * 26, (t - 2) * tall)], 0.9) }
            }
            grown(b, scene, &r, 0, -17, 26, 4); grown(b, scene, &r, 0, 0, 48, 1)
        case .spring:   // a sword nobody could pull out
            b.isolated {
                b.ctx.translateBy(x: 0, y: -20); b.ctx.rotate(by: 0.1)
                solid(steel) { p in p.move(to: pt(-3.6, 4)); p.addLine(to: pt(-3.6, -32)); p.addLine(to: pt(3.6, -32)); p.addLine(to: pt(3.6, 4)) }
                b.stroke(shape { p in p.move(to: pt(0, 2)); p.addLine(to: pt(0, -30)) }, steel.dark, 1)
                solid(rust) { p in p.move(to: pt(-13, -32)); p.addLine(to: pt(13, -32)); p.addLine(to: pt(12, -37)); p.addLine(to: pt(-12, -37)) }
                b.stroke(shape { p in p.move(to: pt(0, -38)); p.addLine(to: pt(0, -47)) }, wood.dark, 4.6); b.circle(0, -50, 3.8, rust.main); b.circle(-0.8, -50.8, 1.4, light(scene))
            }
            solid(c) { p in p.move(to: pt(-26, 3)); p.addLine(to: pt(-20, -14)); p.addLine(to: pt(-7, -24)); p.addLine(to: pt(11, -23)); p.addLine(to: pt(21, -11)); p.addLine(to: pt(26, 3)) }
            crack(b, c, [(1, -23), (5, -15), (1, -9)]); grown(b, scene, &r, -13, -18, 16, 4); tufts(b, scene, &r, 22)
        case .bombsite:   // a cannon older than any of them
            solid(wood) { p in p.addLines(between: [pt(38, 2), pt(35, -6), pt(4, -30), pt(-9, -24), pt(-4, -14)]) }
            b.isolated {
                b.ctx.translateBy(x: 2, y: -30); b.ctx.rotate(by: 0.2)
                let bronze: Shades = (.hex(0x9DB08C), .hex(0x5E7F6C), .hex(0x2F4A42))
                solid(bronze) { p in p.addLines(between: [pt(-43, -5.4), pt(-39, -7.6), pt(-37, -5.6), pt(18, -10), pt(23, -7), pt(23, 7), pt(18, 10), pt(-37, 5.6), pt(-39, 7.6), pt(-43, 5.4)]) }
                for x in [-20.0, 2, 14] { b.stroke(shape { p in p.move(to: pt(x, -8 - x * 0.06)); p.addLine(to: pt(x, 8 + x * 0.06)) }, bronze.dark, 2) }
                b.oval(-42, 0, 2, 4, ink); b.circle(26, 0, 3.6, bronze.main); grown(b, scene, &r, -8, -7, 18, 5)
            }
            b.stroke(CGPath(ellipseIn: CGRect(x: -17, y: -33, width: 35, height: 35), transform: nil), wood.dark, 6.4); b.stroke(CGPath(ellipseIn: CGRect(x: -17, y: -33.4, width: 35, height: 35), transform: nil), wood.light, 3.6)
            for i in 0..<5 { let a = Double(i) * .pi / 5 + 0.2; b.stroke(shape { p in p.move(to: pt(0.5 - cos(a) * 16, -15.5 - sin(a) * 16)); p.addLine(to: pt(0.5 + cos(a) * 16, -15.5 + sin(a) * 16)) }, wood.main, 2.8) }
            b.circle(0.5, -15.5, 4.4, rust.main); b.circle(0.5, -15.5, 1.8, rust.dark)
            for (x, y) in [(-30.0, -3.0), (-22, -3), (-26, -9)] { b.solid(CGPath(ellipseIn: CGRect(x: x - 4.4, y: y - 4.4, width: 8.8, height: 8.8), transform: nil), steel, style) }
            tufts(b, scene, &r, 32)
        case .blocks:   // a mine cart nobody came back for
            for x in [-38.0, -20, -2, 16, 32] { BlocksPainter.tile(b, x, -2, 9, 5, BlocksPainter.bark, style, seed: Int(x), rough: 0.6) }
            BlocksPainter.tile(b, -42, -5, 84, 3, (steel.main, steel.dark, steel.dark), style, rough: 0.4)
            let load: [(Double, Double, Double, Shades, CGColor?)] = [(-14, -34, 15, BlocksPainter.slate, BlocksPainter.copper.light), (1, -36, 16, BlocksPainter.slate, BlocksPainter.lime.main), (16, -33, 14, BlocksPainter.slate, BlocksPainter.turf.light), (-5, -49, 13, BlocksPainter.slate, BlocksPainter.copper.light), (10, -50, 9, BlocksPainter.lime, nil)]
            for (i, l) in load.enumerated() { BlocksPainter.cube(b, l.0, l.1, l.2, l.3, style, seed: 50 + i, flecks: l.4) }
            BlocksPainter.tile(b, -28, -38, 56, 24, rust, style, seed: 7, texel: 4); BlocksPainter.tile(b, -31, -40, 62, 5, (steel.main, steel.dark, ink), style, seed: 2, rough: 0.5)
            for x in [-24.0, 0, 21] { b.fill(BlocksPainter.rect(x, -35, 3, 20), rust.dark) }
            for x in [-20.0, 9] { BlocksPainter.tile(b, x, -16, 12, 12, (steel.main, steel.dark, ink), style, seed: 5, rough: 0.5); b.fill(BlocksPainter.rect(x + 4, -12, 4, 4), steel.light) }
            BlocksPainter.moss(b, -31, -40, 26, 6, style, seed: 3); tufts(b, scene, &r, 36)
        case .lawn:   // a barrow somebody never emptied
            b.stroke(shape { p in p.move(to: pt(-20, -20)); p.addLine(to: pt(40, -33)) }, wood.dark, 4.4); b.stroke(shape { p in p.move(to: pt(14, -18)); p.addLine(to: pt(18, 1)) }, wood.main, 4)
            for (x, y, s) in [(-12.0, -31.0, 9.0), (2, -34, 11), (13, -31, 8)] { b.solid(CGPath(ellipseIn: CGRect(x: x - s, y: y - s * 0.7, width: s * 2, height: s * 1.5), transform: nil), LawnPainter.soil, style) }
            for (i, x) in [-14.0, -4, 6, 15].enumerated() { let h = [18.0, 25, 20, 13][i]; b.stroke(shape { p in p.move(to: pt(x, -34)); p.addLine(to: pt(x + 1, -34 - h * 0.7)) }, LawnPainter.leaf.main, 1.8); BackdropPainter.leafBlade(b, x, -36, 9, i % 2 == 0 ? -0.5 : -2.6, style, tone: i % 3); BackdropPainter.blossom(b, x + 1, -35 - h * 0.7, 5.6, i % 3, style) }
            solid(rust) { p in p.addLines(between: [pt(-30, -33), pt(25, -33), pt(15, -11), pt(-15, -11)]) }
            b.stroke(shape { p in p.move(to: pt(-30, -33)); p.addLine(to: pt(25, -33)) }, rust.light, 2.4); crack(b, rust, [(4, -31), (1, -23), (5, -16)])
            b.stroke(CGPath(ellipseIn: CGRect(x: -31, y: -17, width: 18, height: 18), transform: nil), ink, 4); b.circle(-22, -8, 3, steel.main)
            grown(b, scene, &r, 4, -12, 16, 4); tufts(b, scene, &r, 32)
        case .summer:   // what's left of a boat
            for (x, tall) in [(24.0, 26.0), (12, 38), (-1, 47), (-14, 54)] {
                b.stroke(shape { p in p.move(to: pt(x, 2)); p.addQuadCurve(to: pt(x - 7, -tall), control: pt(x + 10, -tall * 0.55)) }, wood.dark, 6)
                b.stroke(shape { p in p.move(to: pt(x, 2)); p.addQuadCurve(to: pt(x - 7, -tall), control: pt(x + 10, -tall * 0.55)) }, wood.light, 3.4)
            }
            solid(wood) { p in p.move(to: pt(-33, 3)); p.addQuadCurve(to: pt(-29, -62), control: pt(-17, -26)); p.addLine(to: pt(-23, -61)); p.addQuadCurve(to: pt(-24, 3), control: pt(-9, -24)) }
            for y in [-8.0, -20] { solid(wood) { p in p.move(to: pt(-25, y)); p.addLine(to: pt(28 + y * 0.4, y + 3)); p.addLine(to: pt(26 + y * 0.4, y + 8)); p.addLine(to: pt(-26, y + 6)) } }
            grown(b, scene, &r, -2, 0, 56, 1); tufts(b, scene, &r, 28)
        case .autumn:   // a dead tree and its crow
            solid((.hex(0x7E6857), .hex(0x52423A), .hex(0x2B2220))) { p in
                p.move(to: pt(-15, 3)); p.addQuadCurve(to: pt(-6, -30), control: pt(-5, -8)); p.addLine(to: pt(-11, -52)); p.addLine(to: pt(-4, -40)); p.addLine(to: pt(1, -66)); p.addLine(to: pt(5, -38)); p.addQuadCurve(to: pt(16, 3), control: pt(4, -8))
            }
            let bark = CGColor.hex(0x4A3B34)
            for (a, m, e, w) in [(pt(-6, -30), pt(-18, -34), pt(-27, -50), 4.4), (pt(-19, -36), pt(-28, -36), pt(-34, -42), 2.4), (pt(4, -34), pt(18, -38), pt(27, -58), 4.4), (pt(17, -42), pt(27, -42), pt(35, -47), 2.4), (pt(-10, -48), pt(-14, -58), pt(-11, -68), 2.6)] {
                b.stroke(shape { p in p.move(to: a); p.addQuadCurve(to: e, control: m) }, bark, w)
            }
            b.oval(0, -20, 3, 4.6, ink)
            solid((.hex(0x4A5068), .hex(0x23262F), .hex(0x101218))) { p in p.move(to: pt(16, -50)); p.addQuadCurve(to: pt(31, -61), control: pt(20, -61)); p.addQuadCurve(to: pt(38, -62), control: pt(35, -67)); p.addLine(to: pt(42, -59)); p.addLine(to: pt(36, -58)); p.addQuadCurve(to: pt(24, -49), control: pt(33, -49)) }
            b.circle(35.4, -62, 0.9, light(scene)); grown(b, scene, &r, 0, 1, 34, 1)
        }
    }
}
