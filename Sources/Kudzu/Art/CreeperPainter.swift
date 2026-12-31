import CoreGraphics

/// Draws a vine between two files, in whatever grows in that scenery.
enum CreeperPainter {
    private struct Look { let stem, shine: CGColor, leaves: [Shades], extra: Extra }
    private enum Extra { case none, berry(CGColor), blossom(CGColor, CGColor), bubble }

    static func image(_ v: Creepers.Vine, scene: Scene, style: ArtStyle, scale: Double) -> CGImage? {
        let r = v.bounds
        return PixelArt.draw(width: r.width, height: r.height, origin: 0, style: style, scale: scale) { b in
            b.ctx.translateBy(x: -r.minX, y: -r.minY)
            paint(b, v, look(scene, style), scene, style)
        }
    }

    private static func look(_ scene: Scene, _ style: ArtStyle) -> Look {
        func green(_ h: Double, _ s: Double, _ l: Double) -> Shades { (.hsl(h - 14, s + 4, l + 13), .hsl(h, s, l), .hsl(h + 10, s, l - 9)) }
        let bark = CGColor.hsl(74, 34, 20), light = CGColor.hsl(78, 38, 42)
        switch scene {
        case .jungle: return Look(stem: bark, shine: light, leaves: [green(98, 50, 28), green(112, 48, 32), green(88, 52, 38)], extra: .none)
        case .forest: return Look(stem: .hsl(28, 32, 20), shine: .hsl(30, 34, 40), leaves: [green(130, 34, 24), green(118, 36, 30), green(100, 38, 34)], extra: .berry(.hex(0xD23B36)))
        case .spring: return Look(stem: .hsl(26, 30, 28), shine: .hsl(28, 32, 48), leaves: [green(96, 52, 42), green(86, 56, 48)], extra: .blossom(.hex(0xF8A8C4), .hex(0xFFD34D)))
        case .summer: return Look(stem: .hsl(80, 34, 24), shine: .hsl(82, 38, 44), leaves: [green(120, 48, 32), green(104, 52, 38)], extra: .blossom(.hex(0xF0605A), .hex(0xFFD34D)))
        case .autumn: return Look(stem: .hsl(22, 38, 20), shine: .hsl(26, 38, 40), leaves: [green(18, 78, 46), green(34, 84, 50), green(6, 66, 42)], extra: .berry(.hex(0x7A2E4A)))
        case .snow: return Look(stem: .hsl(22, 24, 24), shine: .hex(0xE3F1FC), leaves: [green(152, 34, 24), green(144, 32, 30)], extra: .berry(.hex(0xDC3F36)))
        case .desert: return Look(stem: .hsl(34, 34, 34), shine: .hsl(38, 44, 58), leaves: [green(82, 26, 44), green(70, 30, 50)], extra: .blossom(.hex(0xF0759C), .hex(0xFFE27A)))
        case .ocean: return Look(stem: .hsl(160, 44, 20), shine: .hsl(156, 42, 42), leaves: [green(158, 48, 30), green(146, 44, 36), green(172, 46, 32)], extra: .bubble)
        }
    }

    private static func paint(_ b: Brush, _ v: Creepers.Vine, _ look: Look, _ scene: Scene, _ style: ArtStyle) {
        let z = v.zoom, tip = v.path.last!
        let stem = shape { p in for (i, q) in v.path.enumerated() { p.begin(i == 0, q) } }
        // A second, thinner one winds around it.
        let twin = shape { p in
            for i in v.path.indices {
                let a = v.path[max(0, i - 1)], c = v.path[min(v.path.count - 1, i + 1)], far = max(0.001, hypot(c.x - a.x, c.y - a.y)), off = sin(Double(i) * 0.85 + Double(v.seed % 7)) * 1.7 * z
                p.begin(i == 0, pt(v.path[i].x - (c.y - a.y) / far * off, v.path[i].y + (c.x - a.x) / far * off))
            }
        }
        b.shadow(style != .pixel, blur: 1.6, drop: 1, alpha: 0.4)
        if style != .pixel { b.stroke(twin, look.stem, 0.9 * z) }
        b.stroke(stem, look.stem, (style == .pixel ? 2.4 : 1.9) * z)
        b.shadow(false)
        if style == .botanical { b.isolated { b.ctx.translateBy(x: -0.3 * z, y: -0.35 * z); b.stroke(stem, look.shine, 0.65 * z) } }
        if scene == .snow, style != .pixel { b.isolated { b.ctx.translateBy(x: 0, y: -0.7 * z); b.stroke(stem, .hex(0xF4FAFF, 0.85), 0.9 * z) } }
        b.circle(tip.x, tip.y, 1.1 * z, look.stem)
        for l in v.leaves { b.isolated {
            b.ctx.translateBy(x: l.foot.x, y: l.foot.y)
            if l.kind == 2, extra(b, l, look.extra, z, style) { return }
            b.ctx.rotate(by: l.angle)
            leaf(b, l, look.leaves[Int(l.tone * Double(look.leaves.count)) % look.leaves.count], scene, style)
        } }
    }

    private static func leaf(_ b: Brush, _ l: Creepers.Leaf, _ c: Shades, _ scene: Scene, _ style: ArtStyle) {
        // Seaweed is long and thin, what grows in the desert is small and thick.
        let n = l.length * (scene == .ocean ? 1.1 : scene == .desert ? 0.72 : 1), path = scene == .ocean ? blade(n) : PlantPainter.leafShape(n, ivy: l.kind == 1 && scene != .desert)
        b.solid(path, c, style)
        guard style == .botanical else { return }
        b.stroke(shape { p in
            p.move(to: pt(n * 0.05, 0)); p.addLine(to: pt(n * 0.85, 0))
            if scene != .ocean { for q in [0.32, 0.55] { for d in [-1.0, 1] { p.move(to: pt(n * q, 0)); p.addLine(to: pt(n * (q + 0.15), d * n * 0.15)) } } }
        }, .rgb(255, 255, 235, 0.3), n * 0.045)
        if scene == .snow { b.isolated { b.ctx.addPath(path); b.ctx.clip(); b.fill(CGPath(rect: CGRect(x: 0, y: cos(l.angle) >= 0 ? -n : n * 0.08, width: n * 1.3, height: n * 0.92), transform: nil), .hex(0xF4FAFF, 0.8)) } }
    }
    private static func blade(_ n: Double) -> CGPath {
        shape { p in
            p.move(to: .zero); p.addCurve(to: pt(n, -n * 0.05), control1: pt(n * 0.3, -n * 0.34), control2: pt(n * 0.6, n * 0.12))
            p.addCurve(to: .zero, control1: pt(n * 0.6, n * 0.34), control2: pt(n * 0.3, n * 0.02)); p.closeSubpath()
        }
    }

    /// Something other than a leaf, right on the stem. False if there's nothing like that here.
    private static func extra(_ b: Brush, _ l: Creepers.Leaf, _ kind: Extra, _ z: Double, _ style: ArtStyle) -> Bool {
        let out = pt(cos(l.angle) * l.length * 0.45, sin(l.angle) * l.length * 0.45), r = l.length * 0.24
        func ball(_ x: Double, _ y: Double, _ r: Double, _ c: CGColor) {
            b.circle(x, y, r, c)
            if style != .pixel { b.circle(x - r * 0.3, y - r * 0.35, r * 0.3, .rgb(255, 255, 255, 0.6)) }
        }
        switch kind {
        case .none: return false
        case .bubble: b.circle(out.x, out.y, r * 0.9, .rgb(190, 235, 255, 0.55)); b.circle(out.x - r * 0.3, out.y - r * 0.3, r * 0.3, .rgb(255, 255, 255, 0.8))
        case .berry(let c):
            b.shadow(style != .pixel, blur: 1.2, drop: 0.8, alpha: 0.35)
            ball(out.x - r * 0.8, out.y, r * 0.85, c); ball(out.x + r * 0.7, out.y + r * 0.3, r * 0.85, c); ball(out.x, out.y - r * 0.9, r * 0.85, c)
            b.shadow(false)
        case .blossom(let c, let middle):
            b.shadow(style != .pixel, blur: 1.2, drop: 0.8, alpha: 0.3)
            for i in 0..<5 { let a = Double(i) / 5 * 2 * .pi + l.tone; b.circle(out.x + cos(a) * r * 0.85, out.y + sin(a) * r * 0.85, r * 0.68, c); b.shadow(false) }
            b.circle(out.x, out.y, r * 0.42, middle)
        }
        return true
    }
}
