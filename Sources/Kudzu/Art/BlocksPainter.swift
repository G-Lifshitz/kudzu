import CoreGraphics
import Foundation

/// A world of cubes: mossy ground on slate, copper trees, a ring of carved stone with
/// something swirling in it, and a dog with corners.
enum BlocksPainter {
    static let turf: Shades = (.hex(0x8CC9AE), .hex(0x4B9384), .hex(0x2F6B63))
    static let earth: Shades = (.hex(0x967149), .hex(0x6C5837), .hex(0x4A3E35))
    static let slate: Shades = (.hex(0x7F8999), .hex(0x565E6E), .hex(0x3A3F4C))
    static let copper: Shades = (.hex(0xE39A55), .hex(0xB5653A), .hex(0x7A3C28))
    static let pale: Shades = (.hex(0xEFE6D2), .hex(0xC0AE97), .hex(0x857361))
    static let bark: Shades = (.hex(0xD9C295), .hex(0xAD9263), .hex(0x583819))
    static let lime: Shades = (.hex(0xF4FFC4), .hex(0xD9F27A), .hex(0x7FA04A))
    static let brass: Shades = (.hex(0xFFE08A), .hex(0xE2B72E), .hex(0x967149))
    static let ink = CGColor.hex(0x24160F)

    static func rect(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGPath { CGPath(rect: CGRect(x: x, y: y, width: max(0, w), height: max(0, h)), transform: nil) }

    /// The one brick everything is built of: visible pixels, light on top, dark underneath.
    /// (x, y) is its top left corner.
    static func tile(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ c: Shades, _ style: ArtStyle, seed: Int = 1, texel: Double? = nil, rough: Double = 1, flecks: CGColor? = nil, shadow: Bool = true) {
        guard w > 0.6, h > 0.6 else { return }
        if shadow { b.shadow(style != .pixel, blur: 1.4, drop: 0.8, alpha: 0.32) }
        b.fill(rect(x, y, w, h), c.main)
        b.shadow(false)
        let t: Double = style == .pixel ? 2 : texel ?? max(1.6, min(w, h) / (style == .paper ? 4 : 7))
        let nx = max(1, Int((w / t).rounded())), ny = max(1, Int((h / t).rounded())), tw = w / Double(nx), th = h / Double(ny)
        var r = SeededRandom(UInt32(truncatingIfNeeded: seed &* 7919 &+ 31))
        if rough > 0, nx * ny > 3 {
            for j in 0..<ny { for i in 0..<nx {
                let q = r.next(), cell = rect(x + Double(i) * tw, y + Double(j) * th, tw, th)
                if q < 0.15 * rough { b.fill(cell, c.light.copy(alpha: style == .pixel ? 1 : 0.42) ?? c.light) } else if q > 1 - 0.2 * rough { b.fill(cell, c.dark.copy(alpha: style == .pixel ? 1 : 0.38) ?? c.dark) }
            } }
        }
        guard ny > 2 else { return }
        if let flecks {
            for (i, j) in [(0.22, 0.24), (0.36, 0.24), (0.64, 0.4), (0.64, 0.54), (0.26, 0.66), (0.4, 0.66), (0.4, 0.78), (0.78, 0.76)] { b.fill(rect(x + (Double(nx) * i).rounded(.down) * tw, y + (Double(ny) * j).rounded(.down) * th, tw, th), flecks) }
        }
        if style == .pixel { return b.fill(rect(x, y, w, th), c.light) }
        b.fill(rect(x, y, w, th), c.light.copy(alpha: 0.5) ?? c.light); b.fill(rect(x, y + h - th, w, th), c.dark.copy(alpha: 0.5) ?? c.dark); b.fill(rect(x + w - tw, y, tw, h), c.dark.copy(alpha: 0.3) ?? c.dark)
        if style == .paper { b.fill(rect(x, y, w * 0.42, h), .rgb(255, 255, 255, 0.1)) }
    }

    /// Stands on `y`, with its middle at `x`.
    static func cube(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ c: Shades, _ style: ArtStyle, seed: Int = 1, flecks: CGColor? = nil) { tile(b, x - s / 2, y - s, s, s, c, style, seed: seed, flecks: flecks) }

    /// A cube of earth with moss over the edge.
    static func sod(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle, seed: Int = 1) { cube(b, x, y, s, earth, style, seed: seed); moss(b, x - s / 2, y - s, s, s * 0.36, style, seed: seed) }

    /// Moss along the top of something `w` wide, hanging down unevenly.
    static func moss(_ b: Brush, _ x: Double, _ y: Double, _ w: Double, _ h: Double, _ style: ArtStyle, seed: Int) {
        var r = SeededRandom(UInt32(truncatingIfNeeded: seed &* 131 &+ 7))
        let n = max(2, Int((w / (style == .pixel ? 2 : max(1.6, w / 8))).rounded())), step = w / Double(n)
        b.fill(rect(x, y, w, h * 0.55), turf.main)
        for i in 0..<n {
            let q = r.next(), at = x + Double(i) * step
            b.fill(rect(at, y, step, h * (q < 0.4 ? 0.7 : q < 0.75 ? 1 : 1.35)), q > 0.55 ? turf.dark : turf.main)
            if r.chance(0.6) { b.fill(rect(at, y, step, h * 0.34), turf.light) }
        }
    }

    // MARK: Ground

    static let column = 16.0

    /// Columns of cubes under a surface that only goes up and down in steps.
    static func ground(_ b: Brush, width: Double, height: Double, _ style: ArtStyle, front: (Double) -> Double, back: (Double) -> Double) {
        b.ctx.setShouldAntialias(false); defer { b.ctx.setShouldAntialias(true) }
        let s = column, far: Shades = (.hex(0x3F8276), .hex(0x2F6B63), .hex(0x234F4C))
        for i in 0...Int(width / s) {
            let x = Double(i) * s, top = (back(x + s / 2) / 4).rounded() * 4
            tile(b, x, top, s, height - top, far, style, seed: i &* 13 &+ 5, texel: 4, rough: 0.5, shadow: false)
        }
        b.shadow(style != .pixel, blur: 2, drop: 1, alpha: 0.3)
        b.fill(shape { p in
            p.move(to: pt(0, height + 10))
            for i in 0...Int(width / s) { let x = Double(i) * s, y = (front(x + s / 2) / 4).rounded() * 4; p.addLine(to: pt(x, y)); p.addLine(to: pt(x + s, y)) }
            p.addLine(to: pt(width + s, height + 10)); p.closeSubpath()
        }, earth.main)
        b.shadow(false)
        for i in 0...Int(width / s) {
            let x = Double(i) * s, top = (front(x + s / 2) / 4).rounded() * 4
            var y = top, row = 0
            while y < height {
                let seed = i &* 37 &+ row &* 101
                var r = SeededRandom(UInt32(truncatingIfNeeded: seed &+ 77))
                let deep = row > 1 || (row == 1 && r.chance(0.45)), ore = deep && r.chance(0.13)
                tile(b, x, y, s, s, deep ? slate : earth, style, seed: seed, texel: 2, flecks: ore ? r.pick([copper.light, turf.light, lime.main]) : nil, shadow: false)
                if row == 0 { moss(b, x, y, s, 6, style, seed: seed) }
                y += s; row += 1
            }
            // Something small on top now and then.
            var r = SeededRandom(UInt32(truncatingIfNeeded: i &* 911 &+ 3))
            let mid = x + s / 2
            switch r.next() {
            case ..<0.2: for (dx, h) in [(-4.0, 4.0), (0, 7), (3, 5)] { b.fill(rect(mid + dx, top - h, 2, h), r.chance(0.5) ? turf.light : turf.main) }
            case ..<0.26: b.fill(rect(mid - 1, top - 6, 2, 6), turf.dark); b.fill(rect(mid - 3, top - 10, 6, 4), copper.light); b.fill(rect(mid - 1, top - 9, 2, 2), brass.light)
            default: break
            }
        }
    }

    // MARK: Things that stand about

    /// A square tree with copper leaves. `h` high, standing on `y`.
    static func tree(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle, seed: Int = 1) {
        let s = h / 8.4, trunk = s * 0.92
        for i in 0..<5 {
            let top = y - Double(i + 1) * s
            tile(b, x - trunk / 2, top, trunk, s + 0.3, bark, style, seed: seed + i, texel: s / 5, rough: 0.5, shadow: false)
            b.fill(rect(x - trunk / 2, top + s * (i % 2 == 0 ? 0.3 : 0.6), trunk * (i % 2 == 0 ? 0.55 : 1), s * 0.2), bark.dark)
        }
        let rows: [(Int, Double, Double)] = [(5, 0, 3.4), (5, 0, 4.4), (3, 0.5, 5.4), (3, -0.5, 6.4), (1, 0, 7.4)]
        for (k, row) in rows.enumerated() { for i in 0..<row.0 {
            if k == 0, i == (seed % 2 == 0 ? 1 : 3) { continue }
            let cx = x + (Double(i) - Double(row.0 - 1) / 2 + row.1) * s
            let leaves: [Shades] = [copper, (.hex(0xF0B060), .hex(0xD9863F), .hex(0x9A4E28)), (.hex(0xD07A44), .hex(0x9A4E30), .hex(0x5E2C20))], top = y - (row.2 + 1) * s
            tile(b, cx - s / 2, top, s + 0.3, s + 0.3, leaves[(i * 2 + k + seed) % 3], style, seed: seed &* 17 &+ k * 7 + i, texel: s / 5, rough: 1.9)
            var r = SeededRandom(UInt32(truncatingIfNeeded: seed &* 41 &+ k * 19 + i))
            let p = s / 5
            for _ in 0..<3 {   // holes, sunny leaves, and a few that hang down
                let gx = cx - s / 2 + r.next(0, 4).rounded(.down) * p, gy = top + r.next(0, 4).rounded(.down) * p
                b.fill(rect(gx, gy, p, p), r.chance(0.5) ? .hex(0x5E2C20) : brass.light)
            }
            if k == 0 { b.fill(rect(cx - s / 2 + r.next(0, 4).rounded(.down) * p, top + s, p, p * (r.chance(0.5) ? 2 : 1)), copper.main) }
        } }
    }

    static func mushroom(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        tile(b, x - s * 0.2, y - s * 0.6, s * 0.4, s * 0.6, pale, style, rough: 0)
        tile(b, x - s * 0.55, y - s * 1.05, s * 1.1, s * 0.5, copper, style, seed: 4, rough: 0.3)
        for (dx, dy) in [(-0.35, -0.95), (0.15, -0.8)] { b.fill(rect(x + dx * s, y + dy * s, s * 0.18, s * 0.18), pale.light) }
    }

    /// Square columns of something that glows.
    static func crystals(_ b: Brush, _ x: Double, _ y: Double, _ h: Double, _ style: ArtStyle) {
        let mixed: Shades = (lime.main, turf.light, turf.main), columns: [(Double, Double, Shades)] = [(-0.3, 0.55, turf), (0.28, 0.7, mixed), (0, 1, lime)]
        for (i, (dx, tall, c)) in columns.enumerated() {
            let w = h * 0.26
            tile(b, x + dx * h - w / 2, y - h * tall, w, h * tall, c, style, seed: i + 3, texel: w / 3, rough: 0.6)
            b.fill(rect(x + dx * h - w * 0.28, y - h * tall + w * 0.4, w * 0.2, h * tall * 0.5), .hex(0xFFFFFF, 0.6))
        }
        tile(b, x - h * 0.5, y - h * 0.14, h, h * 0.16, slate, style, seed: 8)
    }

    // The portal: # is stone, o is whatever is behind it.
    static let ring = ["..#....#..", "..######..", ".##oooo##.", "##oooooo##", "#oooooooo#", "#oooooooo#", "##oooooo##", ".##oooo##.", "..######.."]
    static let brick = 12.0
    static var portalSize: CGSize { CGSize(width: brick * 10, height: brick * 9) }

    private static func cells(_ kind: Character, _ body: (Int, Int) -> Void) { for (j, row) in ring.enumerated() { for (i, c) in row.enumerated() where c == kind { body(i, j) } } }

    /// Its top left corner is (0,0).
    static func frame(_ b: Brush, _ style: ArtStyle) {
        cells("#") { i, j in
            tile(b, Double(i) * brick, Double(j) * brick, brick + 0.2, brick + 0.2, (i * 3 + j) % 5 == 0 ? (pale.light, .hex(0xA8987E), pale.dark) : pale, style, seed: i * 11 + j)
        }
        // Carved signs that shine a little.
        for (i, j) in [(0, 4), (9, 5), (4, 1), (5, 1), (1, 7), (8, 2)] { let x = Double(i) * brick, y = Double(j) * brick; b.fill(rect(x + 4, y + 2, 2, 8), turf.light); b.fill(rect(x + (j % 2 == 0 ? 6 : 2), y + 4, 4, 2), turf.light) }
        moss(b, 0, brick * 3, brick * 2, 5, style, seed: 9); moss(b, brick * 6, brick, brick * 2, 5, style, seed: 4)
    }

    static let turns = 6
    /// What's inside, at one of a few moments. It creeps round, and never gets much lighter or darker.
    static func swirl(_ b: Brush, _ turn: Int, _ style: ArtStyle) {
        // Otherwise the seams show as a grid.
        b.ctx.setShouldAntialias(false); defer { b.ctx.setShouldAntialias(true) }
        let t = 4.0, middle = pt(brick * 5, brick * 5), phase = Double(turn) / Double(turns) * 2 * .pi
        let shades: [CGColor] = [style == .pixel ? .hex(0x173D2B) : .hex(0x234F4C), .hex(0x2F6B63), .hex(0x3E8076), .hex(0x4B9384), .hex(0x8CC9AE)]
        cells("o") { i, j in
            for u in 0..<3 { for v in 0..<3 {
                let x = Double(i) * brick + Double(u) * t, y = Double(j) * brick + Double(v) * t, dx = x + 2 - middle.x, dy = y + 2 - middle.y
                let far = hypot(dx, dy), wave = 0.5 + 0.5 * sin(atan2(dy, dx) * 2 + far * 0.16 - phase)
                b.fill(rect(x, y, t + 0.1, t + 0.1), far < 6 ? lime.main : shades[min(4, Int(wave * wave * 5))])
            } }
        }
        for i in 0..<9 {   // sparks on their way in
            let q = (Double(i) / 9 + Double(turn) / Double(turns)).truncatingRemainder(dividingBy: 1), far = 46 * (1 - q), a = Double(i) * 2.4 + q * 2.2
            let x = ((middle.x + cos(a) * far * 0.9) / t).rounded(.down) * t, y = ((middle.y + sin(a) * far * 0.8) / t).rounded(.down) * t
            if far > 8, far < 40 { b.fill(rect(x, y, t, t), i % 3 == 0 ? copper.light : lime.main) }
        }
    }

    // MARK: The dispenser

    /// An old stone head on a plinth, with a brass spout to spit arrows and a key to wind it up. Looks left.
    static func dispenser(_ b: Brush, _ style: ArtStyle) {
        tile(b, 8, -31, 5, 3, brass, style, rough: 0); tile(b, 12, -36, 3.4, 13, brass, style, rough: 0.3); tile(b, 14, -36, 4.6, 4, brass, style, rough: 0); tile(b, 14, -27, 4.6, 4, brass, style, rough: 0)
        tile(b, -16, -9, 32, 9, slate, style, seed: 3)
        tile(b, -12, -37, 23, 28, (.hex(0xA9B0B8), .hex(0x7F8999), .hex(0x565E6E)), style, seed: 6, texel: 2.9)
        tile(b, -14, -42, 27, 7, slate, style, seed: 5); moss(b, -14, -42, 27, 5, style, seed: 12)
        for x in [-9.0, -0.6] { b.fill(rect(x, -31, 6, 4.4), ink); b.fill(rect(x, -30, 3, 3), lime.main) }   // it squints
        b.fill(rect(-3.6, -28, 3.4, 7), slate.main)
        tile(b, -20, -21, 13, 9, brass, style, seed: 2, rough: 0.4); tile(b, -23, -22.4, 4, 11.8, brass, style, rough: 0); b.fill(rect(-23.6, -19.4, 2.4, 5.6), ink)
    }
    static let spout = CGPoint(x: -23, y: 16)

    /// Points left, its middle on (0,0).
    static func arrow(_ b: Brush, _ style: ArtStyle) {
        tile(b, -7, -1, 15, 2.2, bark, style, rough: 0)
        b.fill(rect(-10, -2.4, 3.6, 5), slate.main); b.fill(rect(-12, -1, 2.6, 2.2), slate.light)
        for y in [-3.0, 1.2] { b.fill(rect(5, y, 5, 2), copper.main) }
    }

    // MARK: Whatever comes out

    enum Monster: Int, CaseIterable { case grumble, stilts, gulper }
    enum Stride: CaseIterable { case left, right, hit }
    static let monsterSize = CGSize(width: 60, height: 62)

    static func monster(_ kind: Monster, _ stride: Stride, style: ArtStyle, scale: Double) -> CGImage? {
        PixelArt.draw(width: monsterSize.width, height: monsterSize.height, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in
            b.ctx.translateBy(x: monsterSize.width / 2, y: monsterSize.height - 5)
            monster(b, kind, stride, style)
        }
    }

    /// Stands on (0,0), looking left.
    static func monster(_ b: Brush, _ kind: Monster, _ stride: Stride, _ style: ArtStyle) {
        let hit = stride == .hit, step: Double = stride == .left ? 1 : -1
        b.isolated {
            if hit { b.ctx.translateBy(x: 2, y: -2); b.ctx.rotate(by: 0.16) }
            switch kind {
            case .grumble:   // one cube, one eye, no manners
                tile(b, -9 + step * 1.5, -5, 7, 5, copper, style, rough: 0); tile(b, 3 - step * 1.5, -5, 7, 5, copper, style, rough: 0)
                for (x, w) in [(-14.0, 5.0), (9, 5)] { tile(b, x, -31, w, 8, pale, style, rough: 0.3); tile(b, x + (x < 0 ? -2 : 3), -34, 4, 5, pale, style, rough: 0) }
                tile(b, -12, -27, 24, 23, copper, style, seed: 21)
                b.fill(rect(-11, -22, 15, 3), copper.dark)   // the brow
                b.fill(rect(-9, -19, 11, hit ? 3 : 7), brass.light); if !hit { b.fill(rect(-7, -18, 4, 5), ink) }
                b.fill(rect(-9, -9.4, 13, hit ? 5 : 3), ink); for x in [-8.0, -1.6] { b.fill(rect(x, -9.4, 2.6, 2.6), pale.light) }
            case .stilts:   // a lantern that got tired of standing still
                for (x, d) in [(-8.0, step * 3), (0, -step * 2), (7, step * 2)] { tile(b, x - 1.5, -23, 3, 12, slate, style, rough: 0); tile(b, x - 1.5 + d, -12, 3, 12, slate, style, rough: 0); b.fill(rect(x - 2.6 + d, -2, 5, 2), slate.dark) }
                tile(b, -12, -43, 24, 21, (slate.main, slate.dark, ink), style, seed: 14)
                tile(b, -8, -47, 16, 5, slate, style, rough: 0.4); tile(b, -2.6, -50, 5.4, 3.6, slate, style, rough: 0)
                for x in [-9.4, -0.4] { b.fill(rect(x, -37.6, 7, hit ? 3 : 7), .hex(0xF0A04A)); if !hit { b.fill(rect(x + 1, -36.6, 3.4, 4), .hex(0xFFE08A)) } }
                b.fill(rect(-7, -28, 12, 2), .hex(0xF0A04A))
            case .gulper:   // mostly mouth
                for (x, d) in [(-6.0, 0.0), (4, 2)] { tile(b, x, -27 + d, 3, 9, turf, style, rough: 0); tile(b, x - 2, -32 + d, 7, 7, pale, style, rough: 0); b.fill(hit ? rect(x - 1.6, -29.4 + d, 5, 1.8) : rect(x - 2, -30.4 + d, 3.6, 4), ink) }
                tile(b, -10 + step, -4, 7, 4, (turf.main, turf.dark, turf.dark), style, rough: 0); tile(b, 5 - step, -4, 7, 4, (turf.main, turf.dark, turf.dark), style, rough: 0)
                tile(b, -14, -20, 29, 17, turf, style, seed: 33)
                let gap: Double = stride == .right ? 5 : 8
                b.fill(rect(-14, -13, 21, gap), .hex(0x4A1F22)); for x in [-13.0, -7.4, -1.8, 3.4] { b.fill(rect(x, -13, 3.4, 3), pale.light) }; for x in [-10.4, -4.6, 0.8] { b.fill(rect(x, -13 + gap - 2.4, 3.2, 2.4), pale.light) }
            }
        }
    }

    static func shades(_ m: Monster) -> Shades { m == .grumble ? copper : m == .stilts ? (.hex(0xF0A04A), slate.main, slate.dark) : turf }

    /// Something it dropped.
    static func gem(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        tile(b, x - s / 2, y - s / 2, s, s, lime, style, seed: 5, rough: 0.6); b.fill(rect(x - s * 0.3, y - s * 0.3, s * 0.24, s * 0.24), .hex(0xFFFFFF))
    }

    static func bone(_ b: Brush, _ x: Double, _ y: Double, _ s: Double, _ style: ArtStyle) {
        tile(b, x - s * 0.36, y - s * 0.12, s * 0.72, s * 0.24, pale, style, rough: 0.2)
        for dx in [-0.5, 0.26] { for dy in [-0.3, 0.02] { tile(b, x + dx * s, y + dy * s, s * 0.26, s * 0.28, (pale.light, pale.light, pale.main), style, rough: 0) } }
    }

    // MARK: Old files

    /// Moss cubes, then square vines, then ore, and a hollow block with someone in it.
    static func growth(_ b: Brush, _ plant: Plant, _ growth: Growth, _ style: ArtStyle) {
        guard growth.dust > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0xC0BE)
        let shape = plant.shape, L = shape.left, R = shape.right, base = min(64, shape.bottom + 3), flip = r.chance(0.5)
        func side(_ q: Double) -> Double { flip ? R - (R - L) * q : L + (R - L) * q }
        let n = 9, step = (R - L) / Double(n)
        for i in 0..<n {   // along the top
            let s = r.next(4.6, 8) * clamp(growth.dust * 1.8 - r.next(0, 0.8)), x = L + (Double(i) + 0.5) * step
            cube(b, x, shape.edge(x) + 2.4, s, turf, style, seed: i + Int(plant.seed % 97))
        }
        if growth.wild > 0 {
            let q = popOut(growth.wild * 1.25), s = 30 * q, x = side(0.03), y = base + 1
            cube(b, side(0.95), y, 22 * q, slate, style, seed: 41, flecks: copper.light); cube(b, side(0.98), y - 22 * q, 13 * popOut(growth.wild * 1.6 - 0.4), slate, style, seed: 43, flecks: lime.main)
            cube(b, x, y, s, slate, style, seed: 44)
            if growth.wild > 0.3, s > 8 {   // mined out
                b.fill(rect(x - s * 0.34, y - s * 0.74, s * 0.68, s * 0.6), .hex(0x14161C)); for d in [-0.17, 0.12] { b.fill(rect(x + d * s, y - s * 0.54, s * 0.12, s * 0.15), lime.main) }
            }
            moss(b, x - s / 2, y - s, s, s * 0.24, style, seed: 5)
            cube(b, x + (flip ? -3 : 3), y - s, 14 * popOut(growth.wild * 1.5 - 0.3), turf, style, seed: 47)
        }
        guard growth.moss > 0 else { return }
        for (i, at) in [0.24, 0.42, 0.63, 0.81].enumerated() {   // vines, a link at a time
            let x = side(at + r.next(-0.04, 0.04)), top = shape.edge(x) + 1, links = Int(easeOut(growth.moss * 1.3 - Double(i) * 0.12) * r.next(5, 9)), k = 3.4
            for j in 0..<max(0, links) where top + Double(j) * k < base - 6 {
                b.fill(rect(x + (j % 3 == 1 ? 1 : 0), top + Double(j) * k, 2.2, k + 0.2), turf.dark)
                if j % 2 == 1 { tile(b, x + (j % 4 == 1 ? 1.6 : -3), top + Double(j) * k, 4, 3.6, turf, style, seed: j, rough: 0.4) }
            }
        }
        for (i, at) in [0.3, 0.46, 0.6, 0.74].enumerated() { cube(b, side(at), base + 1.5, [9.0, 13, 10, 7][i] * popOut(growth.moss * 1.5 - Double(i) * 0.15), i == 1 ? earth : turf, style, seed: 60 + i) }
        if growth.moss > 0.7 { moss(b, side(0.46) - 6.5, base - 11.5, 13, 5, style, seed: 8); mushroom(b, side(0.6), base - 8, 7 * popOut(growth.moss * 2 - 1.2), style) }
    }

    /// It all comes apart into little cubes.
    static func burst(_ b: Brush, _ plant: Plant, _ t: Double, _ style: ArtStyle) {
        let q = clamp(t / 0.95), away = 1 - clamp((t - 0.4) / 0.5)
        guard away > 0, t > 0 else { return }
        var r = SeededRandom(plant.seed ^ 0x51AB)
        b.isolated {
            b.ctx.setAlpha(away)
            for i in 0..<26 {
                let a = r.next(-.pi, 0.4), far = r.next(16, 58) * easeOut(q * 1.2), s = r.next(3.4, 8) * (1 - q * 0.4), c = [turf, turf, copper, slate, lime][i % 5], turn = r.next(-4, 4) * q
                b.isolated { b.ctx.translateBy(x: 32 + cos(a) * far, y: 38 + sin(a) * far + 52 * q * q); b.ctx.rotate(by: turn); tile(b, -s / 2, -s / 2, s, s, c, style, seed: i, rough: 0.5) }
            }
        }
    }

    // MARK: The dog

    private static let coat: Shades = (.hex(0xFFF6E6), .hex(0xEFE0C4), .hex(0xAD9263)), patch: Shades = (.hex(0x967149), .hex(0x7A4E2A), .hex(0x4A3E35)), cloth: Shades = (.hex(0x7FB8FF), .hex(0x3F6394), .hex(0x24365E))

    /// Its neck is at (0,0).
    private static func head(_ b: Brush, _ style: ArtStyle, blink: Bool, open: Double) {
        tile(b, -9, -14, 16, 13.6, coat, style, seed: 3, rough: 0.3)
        tile(b, 0, -14, 7, 6.6, patch, style, seed: 5, rough: 0.3)
        tile(b, -15, -7, 8, 6, (coat.light, coat.light, coat.main), style, rough: 0); b.fill(rect(-16, -8, 3.6, 3.4), ink)
        if open > 0 { b.fill(rect(-13, -1, 5, 2.6 * open), .hex(0xB5432A)) }
        tile(b, 4, -13, 5, 10, patch, style, seed: 6, rough: 0.3); tile(b, -10, -15, 4, 6.4, patch, style, seed: 7, rough: 0.3)
        for x in [-6.4, -0.4] { b.fill(blink ? rect(x - 0.4, -7.4, 3.2, 1.2) : rect(x, -9.4, style == .pixel ? 2 : 2.2, style == .pixel ? 4 : 3.2), ink) }
    }

    /// Sits on (0,0), looking left.
    static func dog(_ b: Brush, _ style: ArtStyle, blink: Bool, chew: Double, look: Double = 0, wag: Double = 0) {
        tile(b, 8, -5, 6, 4, coat, style, rough: 0); tile(b, 12, -10 + wag * 10, 4, 8, patch, style, rough: 0)
        tile(b, -5, -17, 13, 17, coat, style, seed: 9, rough: 0.3); tile(b, 0, -9, 11, 9, coat, style, seed: 10, rough: 0.3); tile(b, 3, -15, 6, 5, patch, style, rough: 0.2)
        tile(b, -7, -9, 4.4, 9, coat, style, rough: 0); tile(b, -1.6, -8, 4, 8, (coat.main, coat.main, coat.dark), style, rough: 0)
        tile(b, -7, -18.6, 15, 4, cloth, style, seed: 2, rough: 0.3); tile(b, -8, -15.4, 6, 4.6, cloth, style, rough: 0)
        b.isolated { b.ctx.translateBy(x: -1 - abs(min(0, chew)) * 1.4, y: -18 + chew * 1.8); b.ctx.rotate(by: look * 0.36 - max(0, chew) * 0.14); head(b, style, blink: blink, open: max(0, chew)) }
    }

    static func runningDog(_ b: Brush, _ style: ArtStyle, gathered: Bool) {
        let far: Shades = (coat.main, coat.dark, coat.dark)
        for (x, y, near) in gathered ? [(-5.0, 0.0, false), (3, 0, false), (-9, -1, true), (7, -1, true)] : [(-15.0, -2.0, false), (10, -2, false), (-11, -1, true), (14, -3, true)] {
            tile(b, x, -9 + y, 4.4, 9, near ? coat : far, style, rough: 0)
        }
        tile(b, 14, -22 + (gathered ? -3 : 0), 4, 8, patch, style, rough: 0); tile(b, 11, -16, 6, 4, coat, style, rough: 0)
        tile(b, -13, -19, 27, 12, coat, style, seed: 9, rough: 0.3); tile(b, 0, -19, 9, 6, patch, style, seed: 4, rough: 0.2)
        tile(b, -15, -21, 5, 11, cloth, style, seed: 2, rough: 0.3)
        b.isolated { b.ctx.translateBy(x: -13, y: -17 + (gathered ? 1 : 0)); head(b, style, blink: false, open: gathered ? 0 : 1) }
    }

    // MARK: Moon

    /// Square, like everything here. 72 points, `phase` as in `World.moonPhase`.
    static func moon(phase: Double, south: Bool, style: ArtStyle, scale: Double) -> CGImage? {
        guard let b = Brush(width: 72, height: 72, scale: scale) else { return nil }
        b.ctx.translateBy(x: 36, y: 36)
        if south { b.ctx.scaleBy(x: -1, y: 1) }
        if style != .pixel { for i in 0..<8 { let r = 32 - Double(i) * 1.6; b.fill(rect(-r, -r, r * 2, r * 2), .rgb(255, 246, 214, 0.02)) } }
        b.fill(rect(-18, -18, 36, 36), .rgb(60, 70, 110, 0.55))
        // Lit from the right while it grows, and from the left while it shrinks.
        let part = (1 - cos(phase * 2 * .pi)) / 2, wide = max(3, (part * 12).rounded() * 3), left = phase < 0.5 ? 18 - wide : -18
        b.isolated {
            b.ctx.clip(to: CGRect(x: left, y: -18, width: wide, height: 36))
            b.fill(rect(-18, -18, 36, 36), .hex(0xFFF6E6))
            for (x, y, s) in [(-12.0, -12.0, 9.0), (3, 0, 9), (-9, 6, 6), (6, -12, 6), (9, 12, 3)] { b.fill(rect(x, y, s, s), .hex(0xE4D8BC)) }
        }
        return b.image
    }
}
