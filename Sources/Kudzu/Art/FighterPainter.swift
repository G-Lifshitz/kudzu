import CoreGraphics
import Foundation

/// The two teams of the Bomb Site, what they hide behind, and what they set off.
/// They're toys: woolly masks and desert jackets on one side, navy helmets and vests on the other.
enum FighterPainter {
    enum Team: CaseIterable { case masks, helmets }
    enum Pose: CaseIterable { case aim, shoot, duck, run, step, hit, cheer, kneel }
    static let size = CGSize(width: 72, height: 60), coverSize = CGSize(width: 76, height: 44)
    /// Where the barrel ends, from the feet, facing left.
    static let muzzle = CGPoint(x: -23, y: 23)

    private static let ink = CGColor.hex(0x24160F)
    private static let skin: Shades = (.hex(0xF0C79C), .hex(0xD9A272), .hex(0xA46C44))
    private static let gun: Shades = (.hex(0x76828C), .hex(0x3D474F), .hex(0x1D242A))

    static func picture(_ team: Team, _ pose: Pose, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: size.width, height: size.height, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in
            b.ctx.translateBy(x: size.width / 2, y: size.height - 5)
            fighter(b, team, pose, style)
        }
    }

    /// Stands on (0,0), facing left.
    static func fighter(_ b: Brush, _ team: Team, _ pose: Pose, _ style: ArtStyle) {
        let coat: Shades = team == .masks ? (.hex(0xB49B6C), .hex(0x86704A), .hex(0x51422B)) : (.hex(0x6E8CB4), .hex(0x3F5F8C), .hex(0x223556))
        let legs = team == .masks ? CGColor.hex(0x5B4A35) : .hex(0x26314A), boot = CGColor.hex(0x1D1815)
        func leg(_ from: CGPoint, _ knee: CGPoint, _ foot: CGPoint) {
            b.stroke(shape { p in p.move(to: from); p.addQuadCurve(to: foot, control: knee) }, legs, 4.6)
            if team == .helmets {   // a knee pad
                let mid: CGPoint = middle(from, foot)
                let kx: Double = mid.x + (knee.x - mid.x) * 0.55, ky: Double = mid.y + (knee.y - mid.y) * 0.55
                b.circle(kx, ky, 2, .hex(0x76828C))
            }
            b.stroke(shape { p in p.move(to: pt(foot.x + 1, foot.y)); p.addLine(to: pt(foot.x - 2.4, foot.y)) }, boot, 3.6)
        }
        func arm(_ from: CGPoint, _ hand: CGPoint) {
            let elbow: CGPoint = pt(middle(from, hand).x, max(from.y, hand.y) + 2.4)
            b.stroke(shape { p in p.move(to: from); p.addQuadCurve(to: hand, control: elbow) }, coat.dark, 4)
            b.circle(hand.x, hand.y, 2, team == .helmets ? ink : skin.main)   // gloves for the helmets
        }
        func body(_ x: Double, _ y: Double, _ h: Double) {
            b.solid(BombsitePainter.box(x - 6.4, y - h, 12.8, h, round: 4.4), coat, style)
            // A pack on the back and a belt.
            b.solid(BombsitePainter.box(x + 4.6, y - h + 1.5, 5, h * 0.62, round: 1.8), (coat.main, coat.dark, coat.dark), style)
            b.fill(BombsitePainter.box(x - 6, y - 3.4, 12, 2), ink)
            if team == .helmets {   // a dark vest over the shirt, pouches, and a radio with its aerial up
                b.solid(BombsitePainter.box(x - 6.6, y - h + 2.2, 11.6, h - 5.4, round: 2.4), (.hex(0x3A4456), .hex(0x252D3D), .hex(0x151B28)), style)
                for px in [-5.4, -1.8, 1.8] { b.fill(BombsitePainter.box(x + px, y - h * 0.5, 2.8, 3.8, round: 0.8), .hex(0x565E6E)) }
                b.stroke(shape { p in p.move(to: pt(x + 8, y - h + 2)); p.addLine(to: pt(x + 9.4, y - h - 8)) }, ink, 0.9)
            } else {   // an open jacket, and a strap of olive pouches across the chest
                b.fill(BombsitePainter.box(x - 4.6, y - h + 1, 4.2, h - 4.4, round: 1.4), .hex(0x3A322A))
                b.fill(BombsitePainter.box(x - 6.2, y - h * 0.56, 11.4, 1.6), .hex(0x583819))
                for px in [-5.8, -2, 1.8] { b.fill(BombsitePainter.box(x + px, y - h * 0.52, 3, 4.6, round: 0.7), .hex(0x636B40)) }
            }
        }
        switch pose {
        case .aim, .shoot:
            let back = pose == .shoot ? 1.8 : 0
            leg(pt(2, -12), pt(6, -7), pt(6.4, -1)); leg(pt(-2, -12), pt(-7, -8), pt(-5.4, -1))
            body(back * 0.6, -10.5, 15.5); head(b, team, back - 1, -31, 0.02, style)
            blaster(b, team, -8 + back, -22, 0, style); arm(pt(3 + back, -21), pt(-5 + back, -20.4)); arm(pt(-2 + back, -20), pt(-13 + back, -21.4))
        case .duck:
            leg(pt(4, -5), pt(10, -7), pt(8, -1)); leg(pt(-1, -5), pt(-9, -8), pt(-5, -1))
            body(1, -3.4, 10); head(b, team, -1.4, -14.4, 0.12, style); blaster(b, team, -3, -7, 1.1, style); arm(pt(2, -9), pt(-3.4, -5))
        case .kneel:
            leg(pt(3, -8), pt(9, -4), pt(11, -1)); leg(pt(-1, -8), pt(-10, -10), pt(-7, -1))
            body(0, -6, 13); head(b, team, -4, -23, -0.22, style); arm(pt(2, -14), pt(-13, -5.4)); arm(pt(-1, -13), pt(-14.4, -8.4))
        case .run, .step:
            let out = pose == .run
            if out { leg(pt(2, -12), pt(9, -10), pt(12.4, -4)); leg(pt(-1, -12), pt(-9, -11), pt(-9, -1.6)) } else { leg(pt(1, -12), pt(6, -6), pt(2.4, -1)); leg(pt(-1, -12), pt(-6, -9), pt(0.6, -4.4)) }
            b.isolated { b.ctx.rotate(by: -0.16); body(1.6, -10, 14.5) }
            head(b, team, -5, -30 + (out ? 0 : 1), 0.04, style); blaster(b, team, -6, -17, -0.24, style); arm(pt(1, -20), pt(-8, -16))
        case .hit:
            b.isolated {
                b.ctx.translateBy(x: 0, y: -6); b.ctx.rotate(by: 0.5)
                leg(pt(2, -6), pt(-3, -1), pt(-8, 1)); leg(pt(-2, -7), pt(-9, -6), pt(-14, -5)); body(0, -5, 14.5); arm(pt(-4, -17), pt(-13, -25)); arm(pt(4, -17), pt(13, -23)); head(b, team, 0, -26, 0.1, style, dizzy: true)
            }
        case .cheer:
            leg(pt(2.4, -12), pt(5, -7), pt(6, -1)); leg(pt(-2.4, -12), pt(-5, -7), pt(-6, -1)); body(0, -10.5, 15.5)
            arm(pt(4, -23), pt(10.4, -39)); arm(pt(-4, -23), pt(-10.4, -38)); blaster(b, team, 11, -41, 0.2, style); head(b, team, 0, -31, 0, style, grin: true)
        }
    }

    private static func head(_ b: Brush, _ team: Team, _ x: Double, _ y: Double, _ turn: Double, _ style: ArtStyle, dizzy: Bool = false, grin: Bool = false) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: turn)
            b.solid(CGPath(ellipseIn: CGRect(x: -7.6, y: -7.4, width: 15, height: 15), transform: nil), team == .masks ? wool : skin, style)
            if team == .masks {   // knitted, with a gap for the eyes and a rolled edge at the neck
                b.fill(BombsitePainter.box(-8, -1.8, 10.8, 5.4, round: 2.6), skin.main)
                b.fill(BombsitePainter.box(-6, 6.2, 11.6, 2.6, round: 1.3), wool.dark)
                b.stroke(shape { p in p.move(to: pt(-5, -4.6)); p.addQuadCurve(to: pt(5.6, -4), control: pt(0.6, -6.4)) }, wool.light, 0.8)
            } else {
                b.fill(shape { p in p.move(to: pt(-7.8, 3)); p.addLine(to: pt(6, 3)); p.addCurve(to: pt(-6, 7), control1: pt(5, 9), control2: pt(-3, 9)); p.closeSubpath() }, .hex(0x252D3D))   // a cloth over the mouth
                let dome = shape { p in p.move(to: pt(-9.4, -1.4)); p.addCurve(to: pt(9, -1.4), control1: pt(-9.4, -13.4), control2: pt(9, -13.4)); p.addLine(to: pt(8.4, 3.4)); p.addLine(to: pt(3.6, 3)); p.addLine(to: pt(2.8, -1.4)); p.closeSubpath() }
                b.solid(dome, (.hex(0x5C7BA8), .hex(0x2E466F), .hex(0x18253F)), style)
                b.fill(BombsitePainter.box(-9.6, -6.4, 18, 1.8), ink)   // goggles, pushed up
                b.fill(BombsitePainter.box(-10.2, -8, 8.6, 4.8, round: 2), ink); b.fill(BombsitePainter.box(-9.2, -7.1, 6.6, 3, round: 1.4), .hex(0x8CC9AE))
            }
            for ex in [-5.4, -0.8] {
                if dizzy { b.stroke(shape { p in p.move(to: pt(ex - 1.4, -0.4)); p.addLine(to: pt(ex + 1.4, 2.4)); p.move(to: pt(ex + 1.4, -0.4)); p.addLine(to: pt(ex - 1.4, 2.4)) }, ink, 1) } else if grin { b.stroke(shape { p in p.move(to: pt(ex - 1.5, 1.8)); p.addQuadCurve(to: pt(ex + 1.5, 1.8), control: pt(ex, -1.6)) }, ink, 1.1) } else { b.oval(ex, 1, style == .pixel ? 1.2 : 1, 1.5, ink) }
            }
        }
    }
    private static let wool: Shades = (.hex(0x5A5148), .hex(0x3A322A), .hex(0x201A15))

    /// A stubby toy, pointing left from its grip: wood and a bent magazine for the masks, all dark with a sight for the helmets.
    private static func blaster(_ b: Brush, _ team: Team, _ x: Double, _ y: Double, _ turn: Double, _ style: ArtStyle) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: turn)
            b.fill(BombsitePainter.box(1, 0, 3, 5.4, round: 0.8), gun.dark)
            if team == .masks {
                b.stroke(shape { p in p.move(to: pt(-3.4, 1.6)); p.addQuadCurve(to: pt(-6.4, 7.6), control: pt(-3.6, 5.6)) }, gun.dark, 2.8)
                b.solid(BombsitePainter.box(-4.6, -2.4, 9, 4.2, round: 1), gun, style)
                b.solid(BombsitePainter.box(-10, -2, 5.8, 3.6, round: 1.2), BombsitePainter.wood, style)
                b.solid(BombsitePainter.box(4, -1.8, 5.4, 4, round: 1.4), BombsitePainter.wood, style)
                b.fill(BombsitePainter.box(-15.4, -1.4, 5.8, 1.8), gun.dark); b.fill(BombsitePainter.box(-14.8, -3, 1.2, 2), gun.dark)
            } else {
                b.fill(BombsitePainter.box(-5.4, 1, 3, 5.4, round: 0.6), gun.dark)
                b.solid(BombsitePainter.box(-9, -2.6, 17, 4.6, round: 1.2), gun, style)
                b.fill(BombsitePainter.box(-3.6, -5, 5.4, 2.2, round: 0.8), gun.dark)
                b.fill(BombsitePainter.box(-15.6, -1.6, 7, 2.2), gun.dark)
            }
        }
    }

    // MARK: Cover

    static func cover(_ kind: Int, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: coverSize.width, height: coverSize.height, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in
            b.ctx.translateBy(x: coverSize.width / 2, y: coverSize.height - 5); cover(b, kind, style)
        }
    }

    /// About 24 high, on (0,0).
    static func cover(_ b: Brush, _ kind: Int, _ style: ArtStyle) {
        switch kind % 4 {
        case 0: BombsitePainter.crate(b, 13, 1, 22, style, tint: (.hex(0xA99A62), .hex(0x74683C), .hex(0x403920))); BombsitePainter.crate(b, -9, 2, 25, style)
        case 1: BombsitePainter.sandbags(b, 0, 2, 20, 3, rows: 3, style)
        case 2: BombsitePainter.drum(b, 13, 1, 26, BombsitePainter.olive, style); BombsitePainter.drum(b, -6, 2, 26, BombsitePainter.rust, style, striped: true); BombsitePainter.sandbag(b, -20, 3, 17, style); BombsitePainter.sandbag(b, 21, 3, 16, style, tone: 1)
        default:   // what's left of a wall
            b.solid(shape { p in p.addLines(between: [pt(-26, 3), pt(-26, -14), pt(-20, -15), pt(-19, -24), pt(3, -24), pt(4, -20), pt(14, -21), pt(16, -13), pt(25, -11), pt(27, 3)]); p.closeSubpath() }, BombsitePainter.stone, style)
            b.stroke(shape { p in for y in [-16.0, -7.5] { p.move(to: pt(-25, y)); p.addLine(to: pt(y < -10 ? 14 : 25, y)) }; for (x, y) in [(-9.0, -24.0), (-16, -15), (3, -15), (-6, -7), (14, -7)] { p.move(to: pt(x, y)); p.addLine(to: pt(x, y + 7.4)) } }, BombsitePainter.stone.dark, style == .pixel ? 1.6 : 0.8)
            BombsitePainter.bulletHole(b, -11, -11, 1.3, style); BombsitePainter.bulletHole(b, 8, -4, 1.1, style)
        }
    }

    // MARK: Bang

    /// 34 wide, 30 high, on (0,0): taped-up packs with a keypad, a clock and a lamp on top. The lamp is at (0, 25).
    static func bomb(_ b: Brush, _ style: ArtStyle) {
        for x in [-14.0, -4.6, 4.8] { b.solid(BombsitePainter.box(x, -13, 9.2, 13, round: 2), BombsitePainter.sack, style) }
        b.fill(BombsitePainter.box(-14.4, -4.4, 28.8, 2.4), .hex(0x3D474F))
        b.stroke(shape { p in p.move(to: pt(-8, -17)); p.addCurve(to: pt(-12, -8), control1: pt(-15, -20), control2: pt(-16, -12)); p.move(to: pt(8, -17)); p.addCurve(to: pt(12, -8), control1: pt(15, -20), control2: pt(16, -12)) }, .hex(0xB5432A), 1.5)
        b.solid(BombsitePainter.box(-9, -21, 18, 15, round: 2), gun, style)
        b.fill(BombsitePainter.box(-7, -19.4, 14, 5, round: 0.8), ink)
        for x in [-5.6, -2.6, 1.0, 4.0] { b.fill(BombsitePainter.box(x, -18.4, 1.7, 3), .hex(0xF0A04A)) }   // four figures, too small to read
        for row in 0..<2 { for col in 0..<4 { b.fill(BombsitePainter.box(-6.6 + Double(col) * 3.5, -13 + Double(row) * 3, 2.5, 2), .hex(0xB9C2C8)) } }
        b.fill(BombsitePainter.box(-1.6, -23, 3.2, 3), gun.dark); b.circle(0, -24, 3.2, .hex(0x5A1D16))
    }

    /// The lamp when it's lit, 24 square.
    static func lamp(_ good: Bool, _ style: ArtStyle) -> CGImage? {
        guard let b = Brush(size: 24, scale: 2) else { return nil }
        let c: (Double, Double, Double) = good ? (110, 235, 120) : (255, 84, 50)
        for i in 0..<8 { b.circle(12, 12, 11 - Double(i), .rgb(c.0, c.1, c.2, 0.06)) }
        if style == .pixel { b.fill(BombsitePainter.box(9, 9, 6, 6), .rgb(c.0, c.1, c.2)) } else { b.circle(12, 12, 3.4, .rgb(c.0, c.1, c.2)); b.circle(11, 11, 1.2, .rgb(255, 255, 255, 0.9)) }
        return b.image
    }

    /// Paint on the ground that says where it goes.
    static func mark(_ b: Brush, _ style: ArtStyle) {
        b.isolated {
            b.ctx.translateBy(x: 0, y: -4); b.ctx.scaleBy(x: 1, y: 0.3)
            let paint = CGColor.hex(0xB5432A, style == .pixel ? 1 : 0.85)
            b.stroke(CGPath(ellipseIn: CGRect(x: -26, y: -14, width: 52, height: 28), transform: nil), paint, 4)
            b.stroke(shape { p in for d in [-1.0, 1] { p.move(to: pt(-11 * d, -8)); p.addLine(to: pt(11 * d, 8)) } }, paint, 5)
        }
    }

    /// Round (0,0), about 9 out.
    static func flash(_ b: Brush, _ style: ArtStyle) {
        func star(_ n: Int, _ far: Double, _ near: Double, _ c: CGColor) { b.fill(shape { p in for i in 0..<n * 2 { let a = Double(i) * .pi / Double(n), r = i % 2 == 0 ? far : near; p.begin(i == 0, pt(cos(a) * r, sin(a) * r)) }; p.closeSubpath() }, c) }
        star(6, 9, 4, .hex(0xF0A04A)); star(6, 6, 2.8, .hex(0xFFE68A))
    }

    /// Round (0,0), about 15 out: what's left where someone was.
    static func poof(_ b: Brush, _ style: ArtStyle) {
        b.shadow(style != .pixel, blur: 1.6, drop: 0.8, alpha: 0.25)
        let list = [(0.0, 0.0, 8.5), (-9, 2, 6), (9, 1, 6.4), (-5, -7, 6.4), (6, -7, 5.8), (1, 7, 6)]
        b.fill(shape { p in for (x, y, r) in list { p.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)) } }, .hex(0xE6D7BC)); b.shadow(false)
        for (x, y, r) in list { b.circle(x - 1, y - 1.4, r * 0.68, .hex(0xFFF6E6)) }
    }

    /// Round (0,0), about 44 out: soft and orange, like something cut out of felt.
    static func blast(_ b: Brush, _ style: ArtStyle) {
        for (size, color, lumps) in [(40.0, CGColor.hex(0x8A3E26), 9), (34, .hex(0xC9582F), 9), (25, .hex(0xE39A55), 8), (14, .hex(0xF7DCA4), 7)] {
            b.shadow(style != .pixel && size > 38, blur: 3, drop: 1, alpha: 0.3)
            b.fill(shape { p in
                p.addEllipse(in: CGRect(x: -size * 0.8, y: -size * 0.8, width: size * 1.6, height: size * 1.6))
                for i in 0..<lumps { let a = Double(i) / Double(lumps) * 2 * .pi + size, r = size * (i % 2 == 0 ? 0.36 : 0.27), d = size * 0.72; p.addEllipse(in: CGRect(x: cos(a) * d - r, y: sin(a) * d - r, width: r * 2, height: r * 2)) }
            }, color); b.shadow(false)
        }
    }

    /// Round (0,0), about 19 out.
    static func smoke(_ b: Brush, _ style: ArtStyle) {
        for (x, y, r, c) in [(-7.0, 4.0, 10.0, 0x4A4744), (7, 3, 11, 0x57524D), (0, -6, 11, 0x6B655E), (-3, -8, 6, 0x827B72)] { b.circle(x, y, r, .hex(UInt32(c), style == .pixel ? 1 : 0.7)) }
    }

    /// A drum with a fire in it, for the night. On (0,0).
    static func fireDrum(_ b: Brush, _ style: ArtStyle) {
        for (w, h, c) in [(8.0, 23.0, 0xC9582F), (5.6, 16, 0xF0A04A), (3, 9, 0xFFE68A)] {
            b.fill(shape { p in
                p.move(to: pt(-w, -24)); p.addCurve(to: pt(-w * 0.2, -24 - h), control1: pt(-w * 1.2, -24 - h * 0.5), control2: pt(-w * 0.1, -24 - h * 0.6)); p.addCurve(to: pt(w * 0.5, -24 - h * 0.62), control1: pt(w * 0.5, -24 - h * 0.7), control2: pt(w * 0.3, -24 - h * 0.45))
                p.addCurve(to: pt(w, -24), control1: pt(w * 1.1, -24 - h * 0.4), control2: pt(w * 1.1, -24 - h * 0.1)); p.closeSubpath()
            }, .hex(UInt32(c)))
        }
        BombsitePainter.drum(b, 0, 1, 27, (.hex(0x8A4A34), .hex(0x5B2C20), .hex(0x2E1711)), style)
        for (x, y) in [(-4.0, -15.0), (4, -10), (0, -5)] { b.oval(x, y, 1.6, 2, .hex(0xF0A04A)) }
    }
}
