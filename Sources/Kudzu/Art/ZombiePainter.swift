import CoreGraphics
import Foundation

/// The neighbours, back from under the lawn. Slow, polite, and not quite all there.
enum ZombiePainter {
    enum Neighbour: CaseIterable { case sleeper, gardener, postie }
    enum Pose: CaseIterable { case left, right, hit, sniff }
    static let size = CGSize(width: 64, height: 68)

    static let skin: Shades = (.hex(0xB6DCC4), .hex(0x8CC9AE), .hex(0x4B9384))
    private static let ink = CGColor.hex(0x24160F), white = CGColor.hex(0xFFF6E6)

    static func clothes(_ who: Neighbour) -> Shades {
        switch who {
        case .sleeper: return (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6D6178))
        case .gardener: return (.hex(0x7FB8FF), .hex(0x3F6394), .hex(0x24365E))
        case .postie: return (.hex(0xE39A55), .hex(0xB5653A), .hex(0x7A3C28))
        }
    }

    static func picture(_ who: Neighbour, _ pose: Pose, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: size.width, height: size.height, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in
            b.ctx.translateBy(x: size.width / 2 + 2, y: size.height - 5); zombie(b, who, pose, style)
        }
    }

    /// An arm out of the ground, `h` high.
    static func hand(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, lean: Double, _ style: ArtStyle, seed: Int = 0) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: lean)
            b.solid(BombsitePainter.box(-h * 0.13, -h * 0.68, h * 0.26, h * 0.7, round: h * 0.08), skin, style)
            b.solid(BombsitePainter.box(-h * 0.18, -h * 0.34, h * 0.36, h * 0.36, round: h * 0.04), clothes(Neighbour.allCases[seed % 3]), style)
            for (dx, a, k) in [(-0.16, -0.5, 0.24), (-0.06, -0.14, 0.3), (0.06, 0.14, 0.29), (0.16, 0.5, 0.22)] {
                b.stroke(shape { p in p.move(to: pt(dx * h * 0.8, -h * 0.7)); p.addLine(to: pt(dx * h + sin(a) * k * h, -h * 0.72 - cos(a) * k * h)) }, skin.main, max(1.6, h * 0.1))
            }
            b.solid(CGPath(ellipseIn: CGRect(x: -h * 0.18, y: -h * 0.8, width: h * 0.36, height: h * 0.24), transform: nil), skin, style)
        }
    }

    /// Stands on (0,0), facing left.
    static func zombie(_ b: Brush, _ who: Neighbour, _ pose: Pose, _ style: ArtStyle) {
        let c = clothes(who), hurt = pose == .hit, tilt = hurt ? 0.3 : pose == .sniff ? -0.26 : pose == .left ? -0.07 : 0.05
        func leg(_ x: Double, _ foot: Double, _ bare: Bool, far: Bool) {
            b.stroke(shape { p in p.move(to: pt(x, -15)); p.addQuadCurve(to: pt(foot, -3), control: pt((x + foot) / 2 - 2, -9)) }, far ? c.dark : c.main, 5.4)
            b.solid(BombsitePainter.box(foot - 6, -4.4, 9, 5, round: 2.2), bare ? skin : (.hex(0x857361), .hex(0x583819), .hex(0x24160F)), style)
            if bare { for i in 0..<3 { b.circle(foot - 5.4 + Double(i) * 1.9, -1, 1, skin.light) } }
        }
        let stride = pose == .left ? (-6.0, 6.0) : pose == .right ? (3.0, -2.0) : (-3.0, 5.0)
        leg(3, stride.1, false, far: true); leg(-2, stride.0, true, far: false)
        b.isolated {
            b.ctx.translateBy(x: 0, y: -13); b.ctx.rotate(by: tilt)
            func arm(_ y: Double, _ dx: Double, _ far: Bool) {
                let from = pt(-1 + (far ? 3 : 0), -15), hand = hurt ? pt(from.x + (far ? 13 : -10), -29 + y) : pt(-20 + dx, -15 + y)
                let elbow: CGPoint = pt(middle(from, hand).x, max(from.y, hand.y) + 3)
                b.stroke(shape { p in p.move(to: from); p.addQuadCurve(to: hand, control: elbow) }, far ? c.dark : c.main, 5)
                let wrist = pt(from.x + (hand.x - from.x) * 0.74, from.y + (hand.y - from.y) * 0.74 + 1)
                b.stroke(shape { p in p.move(to: wrist); p.addLine(to: hand) }, skin.main, 3.4)
                b.stroke(shape { p in for d in [-1.6, 0.4, 2.4] { p.move(to: hand); p.addLine(to: pt(hand.x - 3.6, hand.y + d + (hurt ? -3 : 1.4))) } }, far ? skin.dark : skin.main, 1.6)
            }
            arm(pose == .left ? 1 : -3, 3, true)
            // The body, torn along the hem.
            b.solid(shape { p in p.addLines(between: [pt(-6.4, -20), pt(6, -20), pt(8, 0), pt(5, 2.4), pt(2.6, -0.4), pt(-0.6, 3), pt(-3, 0), pt(-6, 2.6), pt(-7.6, 0)]); p.closeSubpath() }, c, style)
            switch who {
            case .sleeper:
                b.stroke(shape { p in for x in [-4.0, 0, 4] { p.move(to: pt(x, -19)); p.addLine(to: pt(x * 1.2, -1)) } }, c.light, style == .pixel ? 1.8 : 1.3)
            case .gardener:
                b.fill(BombsitePainter.box(-6.6, -20, 13, 7), .hex(0xDC3F36))
                for x in [-4.0, 3] { b.fill(BombsitePainter.box(x, -20, 2, 8), c.main) }
                b.solid(BombsitePainter.box(-4.6, -10, 7, 6, round: 1), (c.light, c.dark, c.dark), style); BackdropPainter.leafBlade(b, -1, -9, 8, -1.9, style, tone: 0)
            case .postie:
                b.stroke(shape { p in p.move(to: pt(-6, -19)); p.addLine(to: pt(7, -5)) }, .hex(0x583819), 2)
                b.solid(BombsitePainter.box(3, -8, 11, 9, round: 1.4), (.hex(0xC98C4C), .hex(0x967149), .hex(0x583819)), style)
                b.isolated { b.ctx.translateBy(x: 8, y: -9); b.ctx.rotate(by: 0.2); b.fill(BombsitePainter.box(-4, -4, 7, 5), white); b.stroke(shape { p in p.move(to: pt(-4, -4)); p.addLine(to: pt(-0.5, -1.4)); p.addLine(to: pt(3, -4)) }, .hex(0xDC3F36), 0.8) }
            }
            arm(pose == .left ? -3 : 1, 0, false)
            b.isolated { b.ctx.translateBy(x: -1.6, y: -26); b.ctx.rotate(by: hurt ? 0.24 : pose == .right ? -0.12 : 0.06); head(b, who, hurt: hurt, sniff: pose == .sniff, style) }
        }
    }

    private static func head(_ b: Brush, _ who: Neighbour, hurt: Bool, sniff: Bool, _ style: ArtStyle) {
        b.solid(CGPath(ellipseIn: CGRect(x: -10, y: -10, width: 18.6, height: 18), transform: nil), skin, style)
        b.solid(CGPath(ellipseIn: CGRect(x: 3.4, y: -2.6, width: 5, height: 6), transform: nil), (skin.main, skin.main, skin.dark), style)   // an ear
        // One eye bigger than the other.
        for (x, y, r) in [(-6.0, -1.6, 2.8), (0.6, -2.2, 3.7)] {
            b.circle(x, y, r + 0.9, skin.dark); b.circle(x, y, r, white)
            if hurt { b.stroke(shape { p in p.move(to: pt(x - 1.6, y - 1.6)); p.addLine(to: pt(x + 1.6, y + 1.6)); p.move(to: pt(x + 1.6, y - 1.6)); p.addLine(to: pt(x - 1.6, y + 1.6)) }, ink, 1) }
            else if sniff { b.stroke(shape { p in p.move(to: pt(x - r, y + 0.6)); p.addQuadCurve(to: pt(x + r, y + 0.6), control: pt(x, y - 2.4)) }, ink, 1.2) }
            else { b.circle(x - (r > 3 ? 0.9 : 0.2), y + 0.5, style == .pixel ? 1.4 : 1.1, ink) }
        }
        if sniff { b.stroke(shape { p in p.move(to: pt(-6.4, 4)); p.addQuadCurve(to: pt(0, 4), control: pt(-3, 7)) }, ink, 1) }
        else { b.oval(-3.2, 4.8, 3.8, hurt ? 2.8 : 1.8, .hex(0x4A3E35)); b.fill(BombsitePainter.box(-5.2, 3, 1.8, 2), white); b.fill(BombsitePainter.box(-1.8, 4.8, 1.8, 1.8), white) }
        if style != .pixel { b.stroke(shape { p in p.move(to: pt(-0.6, -9)); p.addLine(to: pt(3.4, -6.4)); for q in [0.25, 0.75] { let x = -0.6 + 4 * q, y = -9 + 2.6 * q; p.move(to: pt(x + 0.8, y - 1.2)); p.addLine(to: pt(x - 0.8, y + 1.2)) } }, .hex(0x4A3E35), 0.7) }
        hat(b, who, style)
    }

    /// Where it sits on a head at (0,0).
    static func hat(_ b: Brush, _ who: Neighbour, _ style: ArtStyle) {
        switch who {
        case .sleeper:   // a nightcap
            let cap = clothes(.sleeper)
            b.solid(shape { p in p.move(to: pt(-9.4, -5.4)); p.addCurve(to: pt(9, -5), control1: pt(-8, -17), control2: pt(5, -17)); p.addCurve(to: pt(15, 4), control1: pt(15, -11), control2: pt(17, -3)); p.addCurve(to: pt(5, -7), control1: pt(12, -3), control2: pt(10, -6)); p.closeSubpath() }, cap, style)
            b.solid(BombsitePainter.box(-10, -7.6, 19, 3.6, round: 1.8), (white, white, .hex(0xC0AE97)), style); b.circle(15, 5, 2.6, white)
        case .gardener:   // a straw hat, bitten
            let straw: Shades = (.hex(0xFFE08A), .hex(0xD9A04A), .hex(0x967149))
            b.solid(shape { p in p.move(to: pt(-6, -7)); p.addCurve(to: pt(6, -7), control1: pt(-6, -18), control2: pt(6, -18)); p.closeSubpath() }, straw, style)
            b.fill(BombsitePainter.box(-6, -9.4, 12, 2.4), .hex(0xDC3F36))
            b.solid(shape { p in p.move(to: pt(-15, -5.4)); p.addQuadCurve(to: pt(13, -6), control: pt(-1, -11)); p.addLine(to: pt(10, -3.6)); p.addLine(to: pt(7.6, -5.4)); p.addLine(to: pt(5, -3.4)); p.addQuadCurve(to: pt(-15, -5.4), control: pt(-6, -5)); p.closeSubpath() }, straw, style)
        case .postie:
            let cap: Shades = (.hex(0x3F6394), .hex(0x24365E), .hex(0x24303C))
            b.solid(shape { p in p.move(to: pt(-9, -5.6)); p.addCurve(to: pt(9, -6), control1: pt(-11, -16), control2: pt(11, -17)); p.closeSubpath() }, cap, style)
            b.solid(shape { p in p.move(to: pt(-8.4, -6.8)); p.addLine(to: pt(1, -6.8)); p.addQuadCurve(to: pt(-14.6, -3.4), control: pt(-7, -3.8)); p.closeSubpath() }, (cap.dark, ink, ink), style); b.circle(-3, -10, 1.9, .hex(0xFFC933))
        }
    }
}
