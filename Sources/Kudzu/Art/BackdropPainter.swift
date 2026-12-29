import CoreGraphics
import Foundation

/// Something standing on the ground, drawn on the bottom edge of its picture.
struct Prop {
    let width, height: Double
    /// Where it may stand, as parts of the screen's width, best first.
    let spots: [Double]
    let draw: (Brush, ArtStyle) -> Void
}

/// Draws what's around the icons: the ground, what stands on it, what lies on the
/// icons, and what drifts through the air or water.
enum BackdropPainter {
    /// Room above the ground for grass and leaves.
    static let headroom = 14.0

    // MARK: Ground

    private static func roll(_ x: Double) -> Double { 0.5 + 0.28 * sin(x * 0.0071 + 1) + 0.22 * sin(x * 0.0173 + 4) }

    /// The front hill's surface, measured down from the top of the picture.
    static func surface(_ x: Double, depth: Double) -> Double { headroom + depth * ((1 - roll(x)) * 0.6 + 0.22) }

    private static func backHill(_ x: Double, depth: Double) -> Double { headroom + depth * (1 - roll(x + 620)) * 0.6 }

    /// The highest ground at `x`, for things standing behind the front hill.
    static func horizon(_ x: Double, depth: Double) -> Double { min(surface(x, depth: depth), backHill(x, depth: depth)) }

    static func ground(_ scene: Scene, width: Double, height: Double, depth: Double, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: width, height: height, origin: 0, style: style, scale: scale, colors: PixelArt.colors(scene)) { b in
            if scene == .blocks { return BlocksPainter.ground(b, width: width, height: height, style, front: { surface($0, depth: depth) }, back: { backHill($0, depth: depth) }) }
            func hill(_ y: (Double) -> Double) -> CGPath {
                shape { p in
                    p.move(to: pt(-20, height + 20))
                    for x in stride(from: -20, through: width + 20, by: 4) { p.addLine(to: pt(x, y(x))) }
                    p.addLine(to: pt(width + 20, height + 20)); p.closeSubpath()
                }
            }
            let c = colors(scene), front = hill { surface($0, depth: depth) }
            b.fill(hill { backHill($0, depth: depth) }, c.back)
            b.shadow(style != .pixel, blur: 2, drop: 1, alpha: 0.3); b.fill(front, c.top); b.shadow(false)
            if style == .botanical { b.fill(front, [(0, c.top), (1, c.bottom)], from: pt(0, headroom), to: pt(0, height)) }
            litter(b, scene, width: width, height: height, depth: depth, style)
        }
    }

    private static func colors(_ scene: Scene) -> (back: CGColor, top: CGColor, bottom: CGColor) {
        switch scene {
        case .forest: return (.hex(0x1F4F40), .hex(0x5C8246), .hex(0x33301D))
        case .jungle: return (.hex(0x1F5A3C), .hex(0x35854A), .hex(0x173D2B))
        case .desert: return (.hex(0xD9A066), .hex(0xF3D195), .hex(0xD09A5A))
        case .snow: return (.hex(0xBCD5EC), .hex(0xFFFFFF), .hex(0xC3DAF0))
        case .ocean: return (.hex(0xC9B482), .hex(0xF1E2B8), .hex(0xC2A56C))
        case .spring: return (.hex(0x5FA845), .hex(0x9BD66E), .hex(0x3F8F4E))
        case .summer: return (.hex(0xE0B26C), .hex(0xFBE3AE), .hex(0xDDAA62))
        case .autumn: return (.hex(0x8A4B22), .hex(0xC98A3E), .hex(0x7A3B17))
        case .bombsite: return (.hex(0xA87C4C), .hex(0xD3AC76), .hex(0x7E5A37))
        case .blocks: return (.hex(0x2F6B63), .hex(0x4B9384), .hex(0x565E6E))
        case .lawn: return (.hex(0x3E7D45), .hex(0x74B04C), .hex(0x4A3E35))
        }
    }

    /// Small things along the front hill.
    private static func litter(_ b: Brush, _ scene: Scene, width: Double, height: Double, depth: Double, _ style: ArtStyle) {
        var r = SeededRandom(77)
        func each(_ gap: Double, _ body: (Double, Double) -> Void) {
            var x = r.next(0, gap)
            while x < width { body(x, surface(x, depth: depth)); x += gap * r.next(0.5, 1.5) }
        }
        switch scene {
        case .snow, .blocks: break   // blocks come with their own
        case .lawn:
            each(120) { x, y in LawnPainter.molehill(b, x, y + r.next(8, max(10, min(depth, 26))), r.next(12, 20), style) }
            each(style == .pixel ? 10 : 5) { x, y in LawnPainter.tuft(b, x, y, r.next(4, 8), style, tone: Int(r.next(0, 3))) }
            each(150) { x, y in   // a dandelion the mower missed
                let h = r.next(10, 15)
                b.stroke(shape { p in p.move(to: pt(x, y + 2)); p.addLine(to: pt(x + 1, y - h)) }, .hex(0x8CC84B), 1.3)
                if r.chance(0.5) { b.circle(x + 1, y - h, 3, .hex(0xFFC933)) } else { b.circle(x + 1, y - h, 3.8, .hex(0xFFFFFF, style == .pixel ? 1 : 0.75)); b.circle(x + 1, y - h, 1.1, .hex(0x967149)) }
            }
        case .jungle, .spring:
            let blades: [CGColor] = scene == .jungle ? [.hex(0x2F8F4E), .hex(0x1F6B45), .hex(0x5FA845)] : [.hex(0x8CC84B), .hex(0x5FA845), .hex(0xC4E06A)]
            each(style == .pixel ? 9 : 4.5) { x, y in
                let h = r.next(4, 10), lean = r.next(-4, 4)
                b.stroke(shape { p in p.move(to: pt(x, y + 2)); p.addQuadCurve(to: pt(x + lean, y - h), control: pt(x, y - h * 0.5)) }, r.pick(blades), style == .pixel ? 2 : 1.5)
            }
            if scene == .spring { each(46) { x, y in blossom(b, x, y - r.next(2, 8), r.next(2.6, 4), r.pick([0, 1, 2]), style) } }
        case .forest:
            each(style == .pixel ? 14 : 8) { x, y in ForestPainter.needles(b, x, y + r.next(-1, 12), r.next(5, 9), &r, style) }
            each(16) { x, y in
                let h = r.next(3, 8), lean = r.next(-4, 4)
                b.stroke(shape { p in p.move(to: pt(x, y + 2)); p.addQuadCurve(to: pt(x + lean, y - h), control: pt(x, y - h * 0.5)) }, r.pick([.hex(0x5FA845), .hex(0x2F8F4E)]), style == .pixel ? 2 : 1.4)
            }
            each(170) { x, y in ForestPainter.cone(b, x, y + r.next(3, 8), 10, r.pick([1.2, -1.2]), style) }
            each(260) { x, y in PlantPainter.mushroom(b, Plant.Mushroom(x: x, height: 8, size: 5, lean: 1), 1, style, base: y + 5) }
        case .autumn:
            each(11) { x, y in leaf(b, x, y + r.next(-1, max(2, min(depth, 20))), r.next(5, 9), r.next(0, 6), Int(r.next(0, 4)), style) }
        case .summer:
            each(48) { x, y in
                let y = y + r.next(5, 14)
                if r.chance(0.5) { SummerPainter.shell(b, x, y, r.next(3, 4.6), style) } else { b.oval(x, y, 2.4, 1.5, .hex(0xC98C4C)) }
            }
        case .bombsite:
            each(26) { x, y in   // worn paving
                let w = r.next(12, 24), h = r.next(3.4, 5), down = r.next(5, max(9, min(depth, 30)))
                b.fill(CGPath(roundedRect: CGRect(x: x, y: y + down, width: w, height: h), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil), r.pick([.hex(0xB78B58), .hex(0xC59C67), .hex(0x9C7447)]))
            }
            each(120) { x, y in BombsitePainter.casing(b, x, y + r.next(3, 9), 6, r.next(-0.6, 0.6), style) }
            each(150) { x, y in
                for d in [-3.0, 0, 3] { b.stroke(shape { p in p.move(to: pt(x, y + 2)); p.addQuadCurve(to: pt(x + d, y - r.next(4, 8)), control: pt(x, y - 2)) }, .hex(0x7F8B4C), style == .pixel ? 2 : 1.2) }
            }
        case .desert, .ocean:
            each(30) { x, y in
                let s = r.next(1, 2.6)
                b.oval(x, y + r.next(4, 14), s * 1.5, s, scene == .desert ? .hex(0xC98C4C) : r.pick([.hex(0xFFFFFF), .hex(0xC2A56C), .hex(0xFFB3C4)]))
            }
        }
    }

    // MARK: Props

    static func props(_ scene: Scene) -> [Prop] {
        switch scene {
        case .snow: return [Prop(width: 90, height: 108, spots: [0.09, 0.9, 0.2, 0.78]) { b, s in b.ctx.scaleBy(x: 1.4, y: 1.4); SnowPainter.snowman(b, s) }]
        case .desert: return [
            Prop(width: 90, height: 124, spots: [0.08, 0.9, 0.2]) { b, s in
                DesertPainter.cactus(b, 42, 124, 104, s, arms: 2, flower: true); DesertPainter.barrel(b, 72, 121, 11, s)
            },
            Prop(width: 70, height: 60, spots: [0.72, 0.3, 0.55]) { b, s in
                DesertPainter.cactus(b, 18, 60, 48, s, arms: 1, flower: false); DesertPainter.skull(b, 48, 57, 1.5, s)
            }]
        case .ocean: return [
            Prop(width: 170, height: 130, spots: [0.1, 0.88, 0.25]) { b, s in
                OceanPainter.weed(b, 26, 130, 112, s, seed: 3)
                OceanPainter.branch(b, 78, 128, 84, (.hex(0xFFB3C4), .hex(0xF0759C), .hex(0xB53E6E)), s, seed: 12)
                OceanPainter.tubes(b, 126, 128, 58, (.hex(0xD9C2FF), .hex(0xA58BE0), .hex(0x6A4FB0)), s)
                OceanPainter.brain(b, 98, 129, 20, (.hex(0xFFC489), .hex(0xF08A3C), .hex(0xB8501F)), s)
            },
            Prop(width: 120, height: 96, spots: [0.68, 0.45, 0.3]) { b, s in
                OceanPainter.weed(b, 94, 96, 84, s, seed: 8)
                OceanPainter.branch(b, 36, 94, 56, (.hex(0xFFC489), .hex(0xF08A3C), .hex(0xB8501F)), s, seed: 5)
                OceanPainter.starfish(b, 64, 86, 11, s)
            }]
        case .jungle: return [
            Prop(width: 214, height: 190, spots: [0.08, 0.92, 0.22]) { b, s in
                TropicPainter.bananaPlant(b, 96, 190, 176, s)
                for (x, h, lean, tone) in [(136.0, 60.0, 0.5, 2), (150, 48, 0.9, 1), (128, 74, 0.1, 0)] { TropicPainter.monstera(b, x, 190, h, lean: lean, s, tone: tone) }
                fern(b, 48, 190, 54, 7, s)
            },
            Prop(width: 170, height: 116, spots: [0.7, 0.4, 0.55]) { b, s in
                b.ctx.translateBy(x: 26, y: 20)
                fern(b, 88, 96, 58, 5, s)
                for (x, h, lean, tone) in [(40.0, 60.0, -0.8, 2), (56, 64, 0.7, 1), (48, 88, 0, 0)] { TropicPainter.monstera(b, x, 96, h, lean: lean, s, tone: tone) }
                blossom(b, 70, 78, 8, 0, s); blossom(b, 24, 84, 6.5, 0, s)
            }]
        case .forest: return [
            Prop(width: 190, height: 200, spots: [0.08, 0.92, 0.24]) { b, s in
                ForestPainter.pine(b, 128, 198, 140, s, tone: 1); ForestPainter.pine(b, 78, 200, 192, s); ForestPainter.pine(b, 32, 200, 92, s, tone: 1); ForestPainter.pine(b, 158, 200, 78, s)
            },
            Prop(width: 120, height: 150, spots: [0.9, 0.78, 0.3]) { b, s in ForestPainter.pine(b, 80, 150, 112, s, tone: 1); ForestPainter.pine(b, 42, 150, 144, s) },
            Prop(width: 118, height: 66, spots: [0.66, 0.42, 0.55]) { b, s in
                fern(b, 86, 66, 40, 5, s); ForestPainter.stump(b, 46, 65, 46, 32, s)
                for (x, h, z) in [(16.0, 20.0, 9.5), (28, 12, 6.5), (74, 14, 7)] { PlantPainter.mushroom(b, Plant.Mushroom(x: x, height: h, size: z, lean: 1), 1, s, base: 65) }
            },
            Prop(width: 70, height: 84, spots: [0.38, 0.5, 0.18]) { b, s in ForestPainter.pine(b, 35, 84, 80, s) }]
        case .spring: return [Prop(width: 110, height: 70, spots: [0.09, 0.9, 0.3]) { b, s in
            for (x, h, c) in [(24.0, 44.0, 0), (46, 56, 1), (66, 38, 2), (86, 50, 0)] {
                b.stroke(shape { p in p.move(to: pt(x + 2, 70)); p.addQuadCurve(to: pt(x, 70 - h), control: pt(x + 5, 70 - h * 0.5)) }, .hex(0x3F8F4E), 2.2)
                leafBlade(b, x + 2, 62, 15, -0.7, s)
                blossom(b, x, 70 - h, 9, c, s)
            }
        }]
        case .summer: return [
            Prop(width: 158, height: 172, spots: [0.09, 0.9, 0.22]) { b, s in SummerPainter.palm(b, 50, 172, 150, lean: 1, s) },
            Prop(width: 150, height: 90, spots: [0.7, 0.4, 0.55]) { b, s in SummerPainter.parasol(b, 44, 90, 84, s); SummerPainter.castle(b, 110, 86, 30, s) }]
        case .bombsite: return [
            Prop(width: 236, height: 170, spots: [0.1, 0.88, 0.26]) { b, s in
                BombsitePainter.arch(b, 112, 172, 196, 156, s)
                BombsitePainter.drum(b, 30, 169, 38, BombsitePainter.olive, s); BombsitePainter.drum(b, 206, 169, 44, BombsitePainter.rust, s, striped: true)
            },
            Prop(width: 156, height: 108, spots: [0.9, 0.74, 0.32]) { b, s in
                BombsitePainter.crate(b, 40, 106, 50, s); BombsitePainter.crate(b, 91, 106, 46, s, tint: (.hex(0xA99A62), .hex(0x74683C), .hex(0x403920))); BombsitePainter.crate(b, 62, 57, 42, s, open: true)
                BombsitePainter.drum(b, 134, 106, 42, BombsitePainter.rust, s, striped: true)
            }]
        case .blocks: return [
            Prop(width: 168, height: 136, spots: [0.1, 0.88, 0.27]) { b, s in
                b.isolated { b.ctx.translateBy(x: 24, y: 22); BlocksPainter.swirl(b, 0, s); BlocksPainter.frame(b, s) }
                BlocksPainter.sod(b, 16, 134, 16, s, seed: 3); BlocksPainter.cube(b, 152, 134, 18, BlocksPainter.pale, s, seed: 8); BlocksPainter.cube(b, 135, 134, 12, BlocksPainter.pale, s, seed: 9); BlocksPainter.mushroom(b, 153, 116, 11, s)
            },
            Prop(width: 150, height: 146, spots: [0.9, 0.76, 0.33]) { b, s in
                BlocksPainter.tree(b, 58, 146, 140, s); BlocksPainter.tree(b, 118, 146, 84, s, seed: 2)
                BlocksPainter.cube(b, 90, 146, 15, BlocksPainter.slate, s, seed: 6, flecks: BlocksPainter.copper.light); BlocksPainter.mushroom(b, 28, 146, 15, s)
            }]
        case .lawn: return [
            Prop(width: 216, height: 172, spots: [0.1, 0.89, 0.27]) { b, s in LawnPainter.cottage(b, 104, 170, 196, 164, s); LawnPainter.tuft(b, 14, 170, 12, s); LawnPainter.tuft(b, 198, 170, 14, s, tone: 1) },
            Prop(width: 170, height: 84, spots: [0.9, 0.75, 0.33]) { b, s in
                for (x, h) in [(40.0, 58.0), (58, 70), (120, 62)] {   // hollyhocks behind it
                    b.stroke(shape { p in p.move(to: pt(x, 82)); p.addQuadCurve(to: pt(x + 3, 82 - h), control: pt(x - 3, 82 - h / 2)) }, LawnPainter.leaf.main, 2.4)
                    for i in 0..<5 { BackdropPainter.blossom(b, x + (i % 2 == 0 ? 3.4 : -3), 86 - h + Double(i) * 8, 6 - Double(4 - i) * 0.5, Int(x) % 3, s) }
                }
                LawnPainter.fence(b, 78, 82, 9, 42, s); LawnPainter.letterbox(b, 151, 82, 52, s)
            }]
        case .autumn: return [Prop(width: 100, height: 60, spots: [0.09, 0.9, 0.3]) { b, s in pumpkin(b, 40, 58, 25, s); pumpkin(b, 80, 59, 14, s) }]
        }
    }

    static func fern(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ n: Int, _ style: ArtStyle) {
        func off(_ i: Int) -> Int { abs(i * 2 - n + 1) }
        for i in (0..<n).sorted(by: { off($0) < off($1) }) {
            let q: Double = Double(i) / Double(n - 1) * 2 - 1, tall: Double = h * (1 - 0.35 * abs(q))
            let endX: Double = x + q * h * 0.62, endY: Double = y - tall * (1 - 0.45 * abs(q))
            let bendX: Double = x + q * h * 0.2, bendY: Double = y - tall * 1.05
            func at(_ t: Double) -> CGPoint {
                let u = 1 - t, a = u * u, b = 2 * u * t, c = t * t
                let px: Double = a * x + b * bendX + c * endX, py: Double = a * y + b * bendY + c * endY
                return pt(px, py)
            }
            b.stroke(shape { p in p.move(to: at(0)); for k in 1...16 { p.addLine(to: at(Double(k) / 16)) } }, .hex(0x1F6B45), 2)
            for k in 3...15 {
                let t = Double(k) / 16, c = at(t), d = at(min(1, t + 0.03)), a = atan2(d.y - c.y, d.x - c.x)
                for side in [-1.0, 1] { leafBlade(b, c.x, c.y, h * 0.19 * (1.15 - t), a + side * 0.95, style, tone: i % 3) }
            }
        }
    }

    static func leafBlade(_ b: Brush, _ x: Double, _ y: Double, _ n: Double, _ angle: Double, _ style: ArtStyle, tone: Int = 0) {
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: angle)
            b.fill(shape { p in p.move(to: .zero); p.addQuadCurve(to: pt(n, 0), control: pt(n * 0.4, -n * 0.34)); p.addQuadCurve(to: .zero, control: pt(n * 0.4, n * 0.34)) },
                   [CGColor.hex(0x3F9A50), .hex(0x2F8F4E), .hex(0x5FA845)][tone])
        }
    }

    static func pumpkin(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        let c: Shades = (.hex(0xFFB866), .hex(0xF08A3C), .hex(0xB8501F))
        b.stroke(shape { p in p.move(to: pt(x, y - s * 1.35)); p.addQuadCurve(to: pt(x + s * 0.28, y - s * 1.8), control: pt(x, y - s * 1.7)) }, .hex(0x4C7A38), s * 0.2)
        for d in [-0.62, 0.62, -0.32, 0.32, 0] { b.solid(CGPath(ellipseIn: CGRect(x: x + d * s - s * 0.42, y: y - s * 1.45, width: s * 0.84, height: s * 1.45), transform: nil), c, style) }
    }

    static func blossom(_ b: Brush, _ x: Double, _ y: Double, _ r: Double, _ color: Int, _ style: ArtStyle) {
        let c = [CGColor.hex(0xF8A8C4), .hex(0xFFFFFF), .hex(0xA58BE0)][color]
        b.shadow(style != .pixel, blur: 1.4, drop: 0.7, alpha: 0.3)
        for i in 0..<5 { let a = Double(i) * 1.257 + x; b.circle(x + cos(a) * r * 0.58, y + sin(a) * r * 0.58, r * 0.5, c) }
        b.shadow(false); b.circle(x, y, r * 0.32, .hex(0xFFC933))
    }

    static func leaf(_ b: Brush, _ x: Double, _ y: Double, _ n: Double, _ angle: Double, _ color: Int, _ style: ArtStyle) {
        let c: Shades = [(.hex(0xF2A24B), .hex(0xE0752C), .hex(0xA8471A)), (.hex(0xFFD968), .hex(0xE8A92E), .hex(0xB87A1C)), (.hex(0xE8694B), .hex(0xC23B2A), .hex(0x8A1F1C)), (.hex(0xC98A4E), .hex(0x9A5A2A), .hex(0x6B3816))][color]
        b.isolated {
            b.ctx.translateBy(x: x, y: y); b.ctx.rotate(by: angle); b.ctx.translateBy(x: -n / 2, y: 0)
            b.stroke(shape { p in p.move(to: pt(-n * 0.25, 0)); p.addLine(to: .zero) }, c.dark, max(0.5, n * 0.07))
            b.solid(shape { p in
                p.move(to: .zero); p.addCurve(to: pt(n, 0), control1: pt(n * 0.15, -n * 0.5), control2: pt(n * 0.65, -n * 0.45)); p.addCurve(to: .zero, control1: pt(n * 0.65, n * 0.45), control2: pt(n * 0.15, n * 0.5)); p.closeSubpath()
            }, c, style)
            if style != .pixel { b.stroke(shape { p in p.move(to: .zero); p.addLine(to: pt(n * 0.85, 0)) }, c.dark, n * 0.05) }
        }
    }

    // MARK: On the icons

    static func hasTopping(_ scene: Scene) -> Bool { [.snow, .spring, .autumn, .forest, .blocks].contains(scene) }

    /// What has fallen on an icon. Extends `SnowPainter.padding` past it on every side.
    static func topping(_ scene: Scene, _ icon: IconShape, seed: UInt32, style: ArtStyle, scale: Double) -> CGImage? {
        if scene == .snow { return SnowPainter.cap(icon, seed: seed, style: style, scale: scale) }
        return PixelArt.draw(width: SnowPainter.box, height: SnowPainter.box, origin: SnowPainter.padding, style: style, scale: scale, colors: PixelArt.colors(scene)) { b in
            var r = SeededRandom(seed)
            if scene == .blocks {
                for i in 0..<6 { let x = r.next(icon.left + 4, icon.right - 4), s = r.next(3.6, 6.8); BlocksPainter.cube(b, x, icon.edge(x) + 1.4, s, BlocksPainter.turf, style, seed: i) }
                let x = r.next(icon.left + 10, icon.right - 10)
                return BlocksPainter.mushroom(b, x, icon.edge(x) + 0.5, 8, style)
            }
            if scene == .forest {
                for _ in 0..<13 { let x = r.next(icon.left + 3, icon.right - 3); ForestPainter.needles(b, x, icon.edge(x) - r.next(-1, 1.5), r.next(5, 9), &r, style) }
                let x = r.next(icon.left + 10, icon.right - 10)
                return ForestPainter.cone(b, x, icon.edge(x) - 3.5, 9, r.pick([1.25, -1.25]), style)
            }
            for _ in 0..<4 {
                let x = r.next(icon.left + 4, icon.right - 4), y = icon.edge(x)
                if scene == .autumn { leaf(b, x, y - 1, r.next(11, 15), r.next(-0.6, 0.6), Int(r.next(0, 4)), style) }
                else { blossom(b, x, y, r.next(3.6, 5.4), r.pick([0, 0, 1]), style) }
            }
        }
    }

    // MARK: In the air

    struct Drift {
        let picture: CGImage?
        /// Size on screen, points a second, opacity, and how many a second on a 1500-point screen.
        let size, speed, alpha, rate: Double
    }

    /// Bits that fall (or rise, in the ocean), far ones first.
    static func drifts(_ scene: Scene, _ style: ArtStyle) -> [Drift] {
        func bit(_ body: (Brush) -> Void) -> CGImage? {
            guard style == .pixel else { let b = Brush(width: 16, height: 16, scale: 4); b.map(body); return b?.image }
            guard let b = Brush(width: 16, height: 16, scale: 0.5) else { return nil }
            body(b); PixelArt.snap(b.ctx, to: PixelArt.colors(scene))
            return b.image
        }
        switch scene {
        case .snow:
            let f = flake(style)
            return [Drift(picture: f, size: 3, speed: 26, alpha: 0.55, rate: 4.5), Drift(picture: f, size: 5, speed: 38, alpha: 0.75, rate: 2.2), Drift(picture: f, size: style == .paper ? 11 : 8, speed: 54, alpha: 0.9, rate: 0.7)]
        case .autumn: return (0..<4).map { c in Drift(picture: bit { leaf($0, 8, 8, 11, 0.4, c, style) }, size: 15, speed: 38, alpha: 1, rate: 0.14) }
        case .spring:
            return [0xF8A8C4, 0xFFD9E6].map { c in Drift(picture: bit { $0.oval(8, 8, 6, 3.6, .hex(UInt32(c))) }, size: 9, speed: 30, alpha: 0.95, rate: 0.4) }
        case .ocean:
            let f = bit { OceanPainter.bubble($0, 8, 8, 6, style) }
            return [Drift(picture: f, size: 6, speed: 34, alpha: 0.7, rate: 0.8), Drift(picture: f, size: 13, speed: 52, alpha: 0.9, rate: 0.28)]
        case .bombsite:
            return [(0xEBCB95, 3.0, 20.0, 1.6), (0xFFF0D0, 2, 13, 1.6)].map { c, size, speed, rate in Drift(picture: bit { $0.circle(8, 8, 6, .hex(UInt32(c))) }, size: size, speed: speed, alpha: 0.6, rate: rate) }
        case .blocks:
            return [(BlocksPainter.copper, 9.0), ((.hex(0xF0B060), .hex(0xD9863F), .hex(0x9A4E28)), 7)].map { c, size in Drift(picture: bit { BlocksPainter.tile($0, 3, 3, 10, 10, c, style, texel: 5, rough: 0.8, shadow: false) }, size: size, speed: 32, alpha: 0.95, rate: 0.2) }
        case .lawn:
            let seed = bit { b in   // on its little umbrella
                b.stroke(shape { p in p.move(to: pt(8, 14)); p.addLine(to: pt(8, 7)); for d in [-5.0, -2.6, 0, 2.6, 5] { p.move(to: pt(8, 7)); p.addLine(to: pt(8 + d, 2.4 + abs(d) * 0.4)) } }, .hex(0xFFFFFF), style == .pixel ? 2 : 1)
                b.oval(8, 14, 1.1, 1.8, .hex(0x967149))
            }
            return [Drift(picture: seed, size: 13, speed: 17, alpha: 0.9, rate: 0.16), Drift(picture: seed, size: 8, speed: 11, alpha: 0.6, rate: 0.14)]
        case .forest:
            return [0x9A5A2A, 0x5FA845].map { c in Drift(picture: bit { ForestPainter.needle($0, 8, 8, 13, 0.9, .hex(UInt32(c)), style) }, size: 13, speed: 34, alpha: 0.95, rate: 0.3) }
        case .jungle, .desert, .summer: return []
        }
    }

    /// What tumbles off a window that's moved, with sizes on screen.
    static func crumbs(_ scene: Scene, _ style: ArtStyle) -> [(CGImage, Double)] {
        func dots(_ colors: [UInt32], _ size: Double, square: Bool = false) -> [(CGImage, Double)] {
            colors.compactMap { c in
                guard let b = Brush(size: 16, scale: 2) else { return nil }
                if style == .pixel || square { b.fill(CGPath(rect: CGRect(x: 3, y: 3, width: 10, height: 10), transform: nil), .hex(c)) } else { b.circle(8, 8, 6, .hex(c)) }
                return b.image.map { ($0, size) }
            }
        }
        switch scene {
        case .snow: return dots([0xFFFFFF, 0xFFFFFF, 0xE3F1FC], 8)
        case .bombsite: return dots([0xEBCB95, 0xCDA068, 0x9C7447], 5.5)
        case .blocks: return dots([0x4B9384, 0x8CC9AE, 0x6C5837], 7, square: true)
        case .lawn: return dots([0x967149, 0x6C5837, 0x8CC84B], 6)
        case .desert, .summer: return dots([0xF7DCA4, 0xEBC07C, 0xC98C4C], 5)
        case .jungle: return dots([0x5FA845, 0x2F8F4E, 0x8CC84B], 6)
        case .ocean, .spring, .autumn, .forest: return drifts(scene, style).compactMap { d in d.picture.map { ($0, d.size) } }
        }
    }

    private static func flake(_ style: ArtStyle) -> CGImage? {
        guard let b = Brush(size: 16, scale: 2) else { return nil }
        switch style {
        case .pixel:
            b.fill(CGPath(rect: CGRect(x: 3, y: 3, width: 10, height: 10), transform: nil), .rgb(255, 255, 255))
        case .paper:
            b.stroke(shape { p in
                for i in 0..<6 {
                    let a = Double(i) * .pi / 3
                    func at(_ r: Double, _ d: Double) -> CGPoint { pt(8 + cos(a + d) * r, 8 + sin(a + d) * r) }
                    p.move(to: pt(8, 8)); p.addLine(to: at(7, 0))
                    for d in [-0.4, 0.4] { p.move(to: at(3.6, 0)); p.addLine(to: at(5.8, d)) }
                }
            }, .rgb(255, 255, 255), 1.3)
        case .botanical:
            for i in 0..<12 { b.circle(8, 8, 7.4 - Double(i) * 0.5, .rgb(255, 255, 255, 0.22)) }
        }
        return b.image
    }

    /// A soft yellow light.
    static func firefly(_ style: ArtStyle) -> CGImage? {
        guard let b = Brush(size: 16, scale: 2) else { return nil }
        if style == .pixel { b.fill(CGPath(rect: CGRect(x: 5, y: 5, width: 6, height: 6), transform: nil), .hex(0xE6F27A)) } else {
            for i in 0..<14 { b.circle(8, 8, 7.8 - Double(i) * 0.5, .rgb(225, 245, 110, 0.03 + Double(i) * 0.012)) }
            b.circle(8, 8, 1.7, .hex(0xFBFFD0))
        }
        return b.image
    }

    static func fish(_ kind: OceanPainter.Fish, _ style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 40, height: 32, origin: 0, style: style, scale: scale) { b in b.ctx.translateBy(x: 19, y: 16); OceanPainter.fish(b, kind, style) }
    }

    /// What rolls along the ground.
    static func roller(_ scene: Scene, _ style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: 32, height: 32, origin: 0, style: style, scale: scale, colors: PixelArt.colors(scene)) { b in
            b.ctx.translateBy(x: 16, y: 16)
            if scene == .summer { SummerPainter.beachBall(b, style) } else if scene == .bombsite { BombsitePainter.tire(b, style) } else { DesertPainter.tumbleweed(b, style) }
        }
    }

    // MARK: Previews

    /// A plain sky, or water, for where there's no wallpaper.
    static func sky(_ b: Brush, _ scene: Scene, width: Double, height: Double) {
        let c: (UInt32, UInt32) = [.jungle: (0x2B6B5A, 0xA8D8A0), .forest: (0x5E93A8, 0xDCE8D2), .desert: (0x5DA9D6, 0xFBE3B5), .snow: (0x5B7FA8, 0xC4D9EC), .ocean: (0x1A6FA8, 0x6CC9D8),
                                    .summer: (0x3FA9E0, 0xCDEFF5), .spring: (0x7CC4F0, 0xDDF3E6), .autumn: (0x8AA8C0, 0xF7D9A8), .bombsite: (0x5F8296, 0xE6CFA2), .blocks: (0x4A7F9E, 0xC9DDD2), .lawn: (0x54719A, 0xF0CFA6)][scene]!
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: width, height: height), transform: nil), [(0, .hex(c.0)), (1, .hex(c.1))], from: .zero, to: pt(0, height))
    }

    /// A little view of the scenery, for the settings window.
    static func preview(_ scene: Scene, style: ArtStyle, width: Double, height: Double, scale: Double) -> CGImage? {
        guard let b = Brush(width: width, height: height, scale: scale) else { return nil }
        sky(b, scene, width: width, height: height)
        let depth = 20.0, tall = 30 + headroom
        func at(_ x: Double) -> Double { height - tall + horizon(x, depth: depth) }
        if let prop = props(scene).first {
            let s = min(0.62, (height - 28) / prop.height), x = width * 0.24
            if let i = PixelArt.draw(width: prop.width, height: prop.height, origin: 0, style: style, scale: scale * s, colors: PixelArt.colors(scene), { prop.draw($0, style) }) {
                b.draw(i, x: x - prop.width * s / 2, y: at(x) + 5 - prop.height * s, width: prop.width * s, height: prop.height * s)
            }
        }
        if let g = ground(scene, width: width, height: tall, depth: depth, style: style, scale: scale) { b.draw(g, x: 0, y: height - tall, width: width, height: tall) }
        if let small = Brush(size: 64, scale: 2) {
            folder(small)
            if let icon = small.image, let shape = IconShape(icon) {
                let z = 0.78, x = width * 0.72 - 32 * z, y = height * 0.44 - 32 * z, p = PlantPainter.padding * z, q = SnowPainter.padding * z
                b.draw(icon, x: x, y: y, size: 64 * z)
                if let art = PlantPainter.image(Plant(seed: 44, shape: shape), days: 130, style: style, scene: scene, scale: scale * z) { b.draw(art, x: x - p, y: y - p, size: PlantPainter.box * z) }
                if hasTopping(scene), let top = topping(scene, shape, seed: 5, style: style, scale: scale * z) { b.draw(top, x: x - q, y: y - q, size: SnowPainter.box * z) }
            }
        }
        return b.image
    }

    /// A plain blue folder, so no macOS artwork ends up in our own pictures.
    static func folder(_ b: Brush) {
        let back = CGMutablePath()
        back.addRoundedRect(in: CGRect(x: 3, y: 11, width: 28, height: 20), cornerWidth: 4, cornerHeight: 4)
        back.addRoundedRect(in: CGRect(x: 3, y: 16, width: 58, height: 38), cornerWidth: 4, cornerHeight: 4)
        b.fill(back, .hex(0x2F86C4))
        let front = CGPath(roundedRect: CGRect(x: 3, y: 21, width: 58, height: 34), cornerWidth: 4, cornerHeight: 4, transform: nil)
        b.fill(front, [(0, .hex(0x8AD4F7)), (1, .hex(0x4AA6DE))], from: pt(0, 21), to: pt(0, 55))
    }
}
