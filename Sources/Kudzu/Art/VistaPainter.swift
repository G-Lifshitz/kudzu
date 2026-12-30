import CoreGraphics
import Foundation

/// The view behind the desktop icons, instead of a wallpaper: a sky, and land as far as the ground.
/// It comes in pieces, so that only what has fine edges needs every pixel of a large display.
struct Vista: Equatable {
    /// `frame` counts from the top left of the display, in points.
    struct Piece {
        let image: CGImage, frame: CGRect
        /// Enlarged without smoothing.
        var blocky = false
    }

    let scene: Scene, style: ArtStyle, size: CGSize
    /// How high the Dock reaches.
    var floor = 0.0
    var pixelsPerPoint = 2.0
    var light = World.Light.day, thirsty = false

    private var number: Int { Scene.allCases.firstIndex(of: scene)! }
    /// Bigger displays get bigger hills, and more of them.
    var unit: Double { clamp(min(size.width, size.height * 1.6) / 1500, 0.6, 1.8) }
    /// How far the land reaches above the Dock.
    var tall: Double { min(size.height * 0.36, size.width * 0.4) }

    /// Back to front. Drawn anew every time, so it's up to whoever asks to keep them.
    func pieces() -> [Piece] { sky() + (scene == .ocean ? [] : clouds()) + [land()].compactMap { $0 } }

    /// All of it in one picture.
    func paint(_ b: Brush) {
        for p in pieces() {
            b.isolated {
                b.ctx.interpolationQuality = p.blocky ? .none : .high
                b.draw(p.image, x: p.frame.minX, y: p.frame.minY, width: p.frame.width, height: p.frame.height)
            }
        }
    }

    // MARK: Light

    /// A colour as it looks at this time of day. Icons and the ground get darker by themselves, this has its own night.
    /// `dark` is for the night: the sky is darkest at the top.
    func tone(_ c: UInt32, dark: Double = 0.62) -> UInt32 {
        switch light {
        case .day: return c
        case .dawn: return mix(c, 0xB8706E, 0.15)
        case .dusk: return mix(c, 0x3A2A5C, 0.36)
        case .night: return mix(mix(c, 0x3A5C92, 0.5), 0x060B1E, dark)
        }
    }

    /// What grows also shows whether the battery is low.
    private func grown(_ c: UInt32) -> UInt32 { tone(thirsty && ![.desert, .summer].contains(scene) ? mix(c, scene == .snow ? 0x8794A8 : 0xA88446, 0.35) : c) }

    // MARK: Sky

    /// The skies of `BackdropPainter.sky`, a little deeper, or white names would be hard to read on them.
    private var heavens: (top: UInt32, low: UInt32) {
        switch scene {
        case .jungle: return (0x1F5F55, 0x74AC80)
        case .forest: return (0x467B94, 0x8FB0A8)
        case .desert: return (0x3A86BC, 0xCFA067)
        case .snow: return (0x486D9A, 0x809FC3)
        case .ocean: return (0x11578E, 0x44A5BF)
        case .summer: return (0x2380C0, 0x6FB4D0)
        case .spring: return (0x3F8CC6, 0x84BCC0)
        case .autumn: return (0x5F82A2, 0xC4966C)
        }
    }

    /// Where the sky is at its lightest, from the top.
    private var horizon: Double { size.height - floor - tall * 0.5 }

    private func sky() -> [Piece] {
        let top = tone(heavens.top, dark: 0.76), low = tone(heavens.low, dark: 0.5), all = CGRect(origin: .zero, size: size)
        switch style {
        case .botanical: return [smooth(top, low)].compactMap { $0.map { Piece(image: $0, frame: all) } }
        case .pixel: return [dotted(top, low)].compactMap { $0 }
        case .paper: return layered(top, low)
        }
    }

    /// Half a pixel a point is plenty for something this smooth. A little noise hides the steps
    /// between one shade and the next, which show as stripes at night.
    private func smooth(_ top: UInt32, _ low: UInt32) -> CGImage? {
        Self.draw(size, scale: 0.5) { b in smooth(b, top, low) }
    }

    private func smooth(_ b: Brush, _ top: UInt32, _ low: UInt32) {
        guard let px = b.ctx.data?.assumingMemoryBound(to: UInt8.self) else { return }
        let w = b.ctx.width, h = b.ctx.height, row = b.ctx.bytesPerRow, end = horizon / 2
        let sun: (x: Double, y: Double, strength: Double) = scene == .ocean ? (0.3, 0, 0.16) : (0.3, end, light == .day ? 0.14 : 0.1)
        let far = Double(min(w * 2, h * 3)) * 0.42, cx = Double(w) * sun.x
        let glow = parts(tone(scene == .ocean ? 0xBFF0F2 : [.snow, .forest].contains(scene) ? 0xE4EEF4 : 0xFFE9BE)), a = parts(top), z = parts(low)
        let noise = Self.noise
        for y in 0..<h {
            let t = clamp(Double(y) / end), q = pow(t, 1.25), line = px + y * row, dy = (Double(y) - sun.y) * 1.5
            let base = (a.0 + (z.0 - a.0) * q, a.1 + (z.1 - a.1) * q, a.2 + (z.2 - a.2) * q)
            for x in 0..<w {
                let dx = Double(x) - cx, d = max(0, 1 - (dx * dx + dy * dy) / (far * far)), g = d * d * sun.strength, n = noise[(y & 127) << 7 | (x & 127)], o = line + x * 4
                o[0] = UInt8(base.0 + (glow.0 - base.0) * g + n); o[1] = UInt8(base.1 + (glow.1 - base.1) * g + n); o[2] = UInt8(base.2 + (glow.2 - base.2) * g + n); o[3] = 255
            }
        }
        if scene == .ocean { rays(b) }
    }

    /// From 0 to 1, for rounding down by chance.
    private static let noise: [Double] = { var r = SeededRandom(31); return (0..<128 * 128).map { _ in r.next(0, 0.999) } }()

    /// Light falling through the water.
    private func rays(_ b: Brush) {
        var r = SeededRandom(6)
        let h = size.height
        for i in 0..<7 {
            let x = size.width * (Double(i) + r.next(0.1, 0.9)) / 7, wide = r.next(30, 90) * unit, long = h * r.next(0.45, 0.8), lean = -long * 0.28
            let ray = shape { p in p.move(to: pt(x, -10)); p.addLine(to: pt(x + wide, -10)); p.addLine(to: pt(x + wide * 2.1 + lean, long)); p.addLine(to: pt(x - wide * 0.6 + lean, long)); p.closeSubpath() }
            let c = tone(0xC4F2F4), strong = light == .night ? 0.05 : 0.11
            b.fill(ray, [(0, .hex(c, strong)), (1, .hex(c, 0))], from: .zero, to: pt(0, long))
        }
    }

    /// Flat steps with a dotted edge between them, as on an old console.
    private func dotted(_ top: UInt32, _ low: UInt32) -> Piece? {
        let block = PlantPainter.block * 2, steps = 9.0
        guard let b = Brush(width: size.width, height: size.height, scale: 1 / block), let px = b.ctx.data?.assumingMemoryBound(to: UInt8.self) else { return nil }
        let w = b.ctx.width, h = b.ctx.height, end = horizon / block, order = [0.0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
        let shades = (0...Int(steps)).map { parts(mix(top, low, Double($0) / steps)) }
        for y in 0..<h {
            let t = pow(clamp(Double(y) / end), 1.15) * steps
            for x in 0..<w {
                // Mostly flat: only the last bit of a step has dots.
                let part = t - t.rounded(.down), dots = clamp((part - 0.55) / 0.45), c = shades[min(Int(steps), Int(t) + (dots > (order[(y & 3) << 2 | (x & 3)] + 0.5) / 16 ? 1 : 0))], o = px + y * b.ctx.bytesPerRow + x * 4
                o[0] = UInt8(c.0); o[1] = UInt8(c.1); o[2] = UInt8(c.2); o[3] = 255
            }
        }
        // Whole blocks, so it may reach a little past the edge.
        return b.image.map { Piece(image: $0, frame: CGRect(x: 0, y: 0, width: Double(w) * block, height: Double(h) * block), blocky: true) }
    }

    /// Sheets of paper, each with a wavy edge that throws a shadow on the one behind it.
    private func layered(_ top: UInt32, _ low: UInt32) -> [Piece] {
        let sheets = 5, deep = 18 * unit, margin = 9.0
        var list = [plain(top, from: 0)].compactMap { $0 }
        for i in 1..<sheets {
            let c = mix(top, low, Double(i) / Double(sheets - 1)), y = horizon * (Double(i) - 0.3) / Double(sheets) + 8, n = Double(i)
            let edge = strip(from: y - margin, high: deep * 2 + margin * 2) { b in
                let sheet = hill(deep * 2 + margin * 2) { x in margin + deep * (1 + 0.6 * sin(x / (210 * unit) + n * 2.1) + 0.4 * sin(x / (87 * unit) + n * 4.3)) }
                b.shadow(true, blur: 5, drop: 1.5, alpha: 0.2); b.fill(sheet, .hex(c)); b.shadow(false)
            }
            list += [edge, plain(c, from: y + deep * 2)].compactMap { $0 }
        }
        return list
    }

    /// One colour, from here down. A single pixel does.
    private func plain(_ c: UInt32, from y: Double) -> Piece? {
        guard let b = Brush(size: 1, scale: 1) else { return nil }
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: 1, height: 1), transform: nil), .hex(c))
        return b.image.map { Piece(image: $0, frame: CGRect(x: 0, y: y, width: size.width, height: size.height - y), blocky: true) }
    }

    // MARK: Clouds

    private func clouds() -> [Piece] {
        let many = [.desert: 2, .jungle: 3, .snow: 4][scene] ?? 5
        var r = SeededRandom(UInt32(200 + number * 7))
        let wide = size.width / Double(many)
        return (0..<many).compactMap { i in
            let long = min(r.next(200, 380) * unit, wide * 0.95), high = long * 0.3, x = wide * Double(i) + r.next(0, max(1, wide - long)), y = horizon * r.next(0.16, 0.62)
            let frame = CGRect(x: x.rounded(), y: y.rounded(), width: long.rounded(), height: high.rounded())
            let puffs = (0..<7).map { k -> CGRect in
                let q = (Double(k) + 0.5) / 7, s = high * (0.24 + 0.2 * sin(q * .pi)) * r.next(0.75, 1.1)
                return CGRect(x: long * (0.12 + 0.76 * q) - s, y: high * 0.82 - s * 1.55, width: s * 2, height: s * 2)
            }
            return picture(frame) { b in
                b.ctx.clip(to: CGRect(x: 0, y: 0, width: long, height: high * 0.86))
                let c = tone(mix(heavens.low, 0xFFFFFF, 0.5)), strong = light == .night ? 0.35 : 0.42, flat = tone(mix(mix(heavens.top, heavens.low, min(1, y / horizon + 0.12)), 0xFFFFFF, 0.14), dark: 0.58)
                let all = shape { p in puffs.forEach { p.addEllipse(in: $0) }; p.addRoundedRect(in: CGRect(x: long * 0.06, y: high * 0.68, width: long * 0.88, height: high * 0.18), cornerWidth: high * 0.09, cornerHeight: high * 0.09) }
                switch style {
                case .botanical: b.fill(all, [(0, .hex(c, strong)), (1, .hex(c, 0.03))], from: pt(0, high * 0.15), to: pt(0, high * 0.86))
                // Quiet, as names may be in front of them.
                case .paper, .pixel: b.fill(all, .hex(flat))
                }
            }
        }
    }

    // MARK: Land

    /// Room under the horizon, down to the bottom of the display.
    private var strip: Double { tall + floor }

    /// Rolling, from 0 to 1. Each `n` is another hill.
    private func roll(_ x: Double, _ n: Double, _ wide: Double) -> Double { 0.5 + 0.3 * sin(x / (wide * unit) + n * 1.7) + 0.2 * sin(x / (wide * 0.43 * unit) + n * 3.1) }

    private func land() -> Piece? {
        strip(from: size.height - strip, high: strip) { b in
            var r = SeededRandom(UInt32(900 + number))
            switch scene {
            case .jungle:
                canopy(b, 0, 0x65A382, 0x88BC90, 0.62, 0.3, 150, &r)
                canopy(b, 1, 0x468F6C, 0x7FBB8C, 0.42, 0.3, 120, &r)
                palms(b, 1, 0.42, 0.3, 120, 0x3A7F60, &r)
                canopy(b, 2, 0x2C7452, 0x57A070, 0.22, 0.26, 105, &r)
            case .forest:
                peaks(b, 0.98, 0x7C9FAC, 0x98B6B2, snow: nil)
                pines(b, 0, 0x5F8F92, 0x8EB0A6, 0.5, 0.24, 170, 17, &r)
                pines(b, 1, 0x3F7470, 0x78A395, 0.33, 0.24, 130, 25, &r)
                pines(b, 2, 0x2A5A4E, 0x4C8068, 0.16, 0.22, 110, 34, &r)
            case .desert:
                mesas(b)
                dune(b, 1, 0xCE9358, 0xDDAE74, 0.4, 0.24, 260)
                dune(b, 2, 0xC4854A, 0xD9A468, 0.2, 0.26, 200)
            case .snow:
                peaks(b, 1, 0x6E8DB4, 0x9DB6D4, snow: 0xB6CAE0)
                ridge(b, 1, 0x8CA8C8, 0xA6BEDA, 0.32, 0.2, 190)
                pines(b, 1, 0x5C7C98, 0xA9C1DA, 0.27, 0.16, 190, 22, &r, sparse: true)
                ridge(b, 2, 0x98B1CE, 0xA8BFD9, 0.16, 0.2, 150)
            case .ocean:
                reef(b, 0, 0x3790B4, 0x46A2BE, 0.62, &r)
                reef(b, 1, 0x237AA0, 0x3C98B4, 0.4, &r)
                reef(b, 2, 0x196488, 0x3A8EA4, 0.24, &r)
            case .spring:
                ridge(b, 0, 0x76AC98, 0x92C2A2, 0.56, 0.26, 230)
                ridge(b, 1, 0x68A462, 0x88BA74, 0.38, 0.24, 180)
                trees(b, 1, [0xD98AAC, 0xE7A9C2, 0xC97BA4], 0.38, 0.24, 180, 15, &r)
                ridge(b, 2, 0x5C9E50, 0x86BC66, 0.18, 0.24, 140)
                trees(b, 2, [0xE093B4, 0xCF7BA0, 0x5E9E58], 0.18, 0.24, 140, 23, &r)
            case .summer:
                sea(b, &r)
            case .autumn:
                ridge(b, 0, 0xA08A8C, 0xCDA98A, 0.58, 0.28, 240)
                ridge(b, 1, 0xB4753F, 0xCB9A5C, 0.38, 0.24, 180)
                trees(b, 1, [0xC0602E, 0xCE8A36, 0xA84A2C], 0.38, 0.24, 180, 16, &r)
                ridge(b, 2, 0x98592B, 0xB9803F, 0.18, 0.24, 140)
                trees(b, 2, [0xB24A26, 0xCB8230, 0x8E3A22, 0xD09A3E], 0.18, 0.24, 140, 25, &r)
            }
        }
    }

    /// How far from the top of the strip a hill is. `up` and `by` are parts of the land's height.
    private func height(_ x: Double, _ n: Double, _ up: Double, _ by: Double, _ wide: Double) -> Double { tall * (1 - up - by * roll(x, n, wide)) }

    private func hill(_ bottom: Double, _ y: (Double) -> Double) -> CGPath {
        shape { p in
            p.move(to: pt(-20, bottom + 20))
            for x in stride(from: -20, through: size.width + 20, by: 3) { p.addLine(to: pt(x, y(x))) }
            p.addLine(to: pt(size.width + 20, bottom + 20)); p.closeSubpath()
        }
    }

    /// In the colours of its style. `low` is the mist at its foot.
    private func fill(_ b: Brush, _ path: CGPath, _ main: UInt32, _ low: UInt32, over: Double = 0.4) {
        let main = grown(main), low = grown(low), top = path.boundingBox.minY
        switch style {
        case .botanical: b.fill(path, [(0, .hex(main)), (1, .hex(low))], from: pt(0, top), to: pt(0, top + tall * over))
        case .paper: b.shadow(true, blur: 5, drop: -1, alpha: 0.28); b.fill(path, .hex(main)); b.shadow(false)
        case .pixel: b.fill(path, .hex(main))
        }
    }

    private func ridge(_ b: Brush, _ n: Double, _ main: UInt32, _ low: UInt32, _ up: Double, _ by: Double, _ wide: Double) {
        fill(b, hill(strip) { height($0, n, up, by, wide) }, main, low)
    }

    /// Something every so often along a hill.
    private func along(_ gap: Double, _ r: inout SeededRandom, _ body: (Double, inout SeededRandom) -> Void) {
        var x = -gap
        while x < size.width + gap { body(x, &r); x += gap * r.next(0.5, 1.5) }
    }

    /// Treetops, close together.
    private func canopy(_ b: Brush, _ n: Double, _ main: UInt32, _ low: UInt32, _ up: Double, _ by: Double, _ wide: Double, _ r: inout SeededRandom) {
        let p = CGMutablePath(), big = (7 + n * 5) * unit
        p.addPath(hill(strip) { height($0, n, up, by, wide) })
        along(big * 1.5, &r) { x, r in let s = big * r.next(0.7, 1.35); p.addEllipse(in: CGRect(x: x - s, y: height(x, n, up, by, wide) - s * 0.75, width: s * 2, height: s * 2)) }
        fill(b, p, main, low)
    }

    private func palms(_ b: Brush, _ n: Double, _ up: Double, _ by: Double, _ wide: Double, _ c: UInt32, _ r: inout SeededRandom) {
        let c = CGColor.hex(grown(c)), n = n
        along(260 * unit, &r) { x, r in
            let y = height(x, n, up, by, wide) + 4, h = r.next(34, 54) * unit, lean = r.next(-10, 10) * unit, top = pt(x + lean, y - h)
            b.stroke(shape { p in p.move(to: pt(x, y)); p.addQuadCurve(to: top, control: pt(x, y - h * 0.6)) }, c, 2.4 * unit)
            for a in stride(from: -2.9, through: 0.2, by: 0.52) {
                let long = h * 0.42, end = pt(top.x + cos(a) * long, top.y + sin(a) * long * 0.6 + long * 0.34), mid = pt(top.x + cos(a) * long * 0.6, top.y + sin(a) * long * 0.8)
                b.fill(shape { p in p.move(to: top); p.addQuadCurve(to: end, control: pt(mid.x, mid.y - 2 * unit)); p.addQuadCurve(to: top, control: pt(mid.x, mid.y + 4 * unit)) }, c)
            }
        }
    }

    /// A line of firs, or a few of them.
    private func pines(_ b: Brush, _ n: Double, _ main: UInt32, _ low: UInt32, _ up: Double, _ by: Double, _ wide: Double, _ tree: Double, _ r: inout SeededRandom, sparse: Bool = false) {
        let p = CGMutablePath()
        if !sparse { p.addPath(hill(strip) { height($0, n, up, by, wide) }) }
        along(tree * unit * (sparse ? 3.4 : 0.62), &r) { x, r in
            let h = tree * unit * r.next(0.8, 1.75), y = height(x, n, up, by, wide) + (sparse ? r.next(0, 26) * unit : 5), w = h * 0.24
            for k in 0..<3 {
                let q = Double(k) / 3, half = w * (0.5 + q * 0.62)
                p.move(to: pt(x, y - h * (1 - q * 0.62))); p.addLine(to: pt(x + half, y - h * (0.6 - q * 0.9))); p.addLine(to: pt(x - half, y - h * (0.6 - q * 0.9))); p.closeSubpath()
            }
        }
        fill(b, p, main, low)
    }

    /// Round trees in several colours.
    private func trees(_ b: Brush, _ n: Double, _ colors: [UInt32], _ up: Double, _ by: Double, _ wide: Double, _ tree: Double, _ r: inout SeededRandom) {
        along(tree * unit * 2.3, &r) { x, r in
            guard r.chance(0.72) else { return }
            let s = tree * unit * r.next(0.6, 1.1), y = height(x, n, up, by, wide) + s * 0.35, c = grown(r.pick(colors))
            b.stroke(shape { p in p.move(to: pt(x, y)); p.addLine(to: pt(x, y - s * 1.2)) }, .hex(mix(c, 0x2A1A16, 0.6)), s * 0.2)
            let crown = shape { p in for (dx, dy, k) in [(-0.48, -1.35, 0.6), (0.48, -1.35, 0.6), (0, -1.85, 0.74), (0, -1.3, 0.66)] { p.addEllipse(in: CGRect(x: x + (dx - k) * s, y: y + (dy - k) * s, width: k * s * 2, height: k * s * 2)) } }
            switch style {
            case .botanical: b.fill(crown, [(0, .hex(mix(c, tone(0xFFF0D8), 0.2))), (1, .hex(mix(c, 0x1E1626, 0.22)))], from: pt(x - s * 0.4, y - s * 2.5), to: pt(x + s * 0.3, y - s * 0.6))
            case .paper: b.shadow(true, blur: 2, drop: 1, alpha: 0.25); b.fill(crown, .hex(c)); b.shadow(false)
            case .pixel: b.fill(crown, .hex(c))
            }
        }
    }

    /// Mountains, with a side in the shade.
    private func peaks(_ b: Brush, _ top: Double, _ main: UInt32, _ low: UInt32, snow: UInt32?) {
        var r = SeededRandom(58), x = -140 * unit
        while x < size.width + 200 * unit {
            let wide = r.next(150, 250) * unit, y = tall * (1 - top * r.next(0.62, 0.97)), foot = tall, slope = (foot - y) / wide, middle = x
            let left = pt(middle - wide, foot), right = pt(middle + wide * 1.1, foot), tip = pt(middle, y)
            // Uneven sides, the same every time.
            let dents = (1...5).map { k in (q: Double(k) / 6, off: r.next(-1, 1) * 9 * unit) }
            let mountain = shape { p in
                p.move(to: tip)
                for d in dents { p.addLine(to: pt(tip.x + (right.x - tip.x) * d.q, tip.y + (foot - tip.y) * d.q + d.off)) }
                p.addLine(to: right); p.addLine(to: pt(right.x, strip + 20)); p.addLine(to: pt(left.x, strip + 20)); p.addLine(to: left)
                for d in dents.reversed() { p.addLine(to: pt(tip.x + (left.x - tip.x) * d.q, tip.y + (foot - tip.y) * d.q - d.off)) }
                p.closeSubpath()
            }
            fill(b, mountain, main, low, over: 0.8)
            b.isolated {
                b.ctx.addPath(mountain); b.ctx.clip()
                if let snow {
                    let deep = (foot - y) * 0.36
                    b.fill(shape { p in
                        p.move(to: pt(tip.x - deep / slope - 20, tip.y - 20)); p.addLine(to: pt(tip.x + deep / slope + 20, tip.y - 20))
                        for k in 0...8 { p.addLine(to: pt(tip.x + (deep / slope + 14) * (1 - Double(k) / 4), tip.y + deep * (k % 2 == 0 ? 0.72 : 1.12))) }
                        p.closeSubpath()
                    }, .hex(tone(snow)))
                }
                let shade = shape { p in
                    p.move(to: pt(tip.x, tip.y - 10))
                    for k in 1...6 { p.addLine(to: pt(tip.x + (k % 2 == 0 ? 6 : -9) * unit + Double(k) * 7 * unit, tip.y + (foot - tip.y) * Double(k) / 6)) }
                    p.addLine(to: pt(right.x + 40, foot)); p.addLine(to: pt(right.x + 40, tip.y - 10)); p.closeSubpath()
                }
                let dark = tone(mix(main, 0x2A3C66, 0.55))
                if style == .botanical { b.fill(shade, [(0, .hex(dark, 0.42)), (1, .hex(dark, 0))], from: pt(0, y), to: pt(0, foot)) } else { b.fill(shade, .hex(dark, 0.3)) }
            }
            x += wide * r.next(0.75, 1.15)
        }
    }

    /// Flat-topped rocks far off.
    private func mesas(_ b: Brush) {
        var r = SeededRandom(17)
        along(520 * unit, &r) { x, r in
            let half = r.next(24, 95) * unit, y = tall * (1 - r.next(0.62, 0.9)), foot = tall * 0.62
            let rock = shape { p in
                p.move(to: pt(x - half, y)); p.addLine(to: pt(x + half * 0.7, y)); p.addLine(to: pt(x + half * 0.74, y + 9 * unit)); p.addLine(to: pt(x + half, y + 12 * unit))
                p.addLine(to: pt(x + half * 1.1, foot * 0.85)); p.addLine(to: pt(x + half * 1.6, foot + 30)); p.addLine(to: pt(x - half * 1.6, foot + 30)); p.addLine(to: pt(x - half * 1.08, foot * 0.85)); p.closeSubpath()
            }
            fill(b, rock, 0xAE7A68, 0xC99A78)
            b.isolated {
                b.ctx.addPath(rock); b.ctx.clip()
                let dark = CGColor.hex(tone(0x8E5650), 0.3)
                for k in 1...3 { b.fill(CGPath(rect: CGRect(x: x - half * 2, y: y + (foot - y) * Double(k) * 0.2, width: half * 4, height: 3.5 * unit), transform: nil), dark) }
                b.fill(shape { p in p.move(to: pt(x + half * 0.35, y - 4)); p.addLine(to: pt(x + half * 0.5, foot + 30)); p.addLine(to: pt(x + half * 2, foot + 30)); p.addLine(to: pt(x + half * 2, y - 4)); p.closeSubpath() }, dark)
            }
        }
    }

    /// Lit from one side, with a sharp crest.
    private func dune(_ b: Brush, _ n: Double, _ main: UInt32, _ low: UInt32, _ up: Double, _ by: Double, _ wide: Double) {
        // Steep on one side and slow on the other.
        func crest(_ x: Double) -> Double {
            let q = (x / (wide * 2.6 * unit) + n * 0.37), part = q - q.rounded(.down)
            return part < 0.68 ? pow(part / 0.68, 1.5) : pow(1 - (part - 0.68) / 0.32, 1.3)
        }
        func y(_ x: Double) -> Double { tall * (1 - up - by * (crest(x) * 0.7 + 0.3 * roll(x, n, wide))) }
        fill(b, hill(strip, y), main, low)
        let long = wide * 2.6 * unit, dark = grown(mix(main, 0x7A3E30, 0.5))
        for k in -1...Int(size.width / long) + 1 {
            let top = (Double(k) + 0.68 - n * 0.37) * long, end = top + long * 0.32
            let shade = shape { p in
                p.move(to: pt(top, y(top)))
                for q in stride(from: 0.0, through: 1, by: 0.1) { let x = top + (end - top) * q; p.addLine(to: pt(x, y(x))) }
                p.addQuadCurve(to: pt(top - long * 0.1, tall * (1 - up + 0.12)), control: pt(top + long * 0.12, tall * (1 - up + 0.03)))
                p.addQuadCurve(to: pt(top, y(top)), control: pt(top + long * 0.05, tall * (1 - up - 0.04))); p.closeSubpath()
            }
            if style == .botanical { b.fill(shade, [(0, .hex(dark, 0.55)), (1, .hex(dark, 0.08))], from: pt(0, y(top)), to: pt(0, tall * (1 - up + 0.12))) } else { b.fill(shade, .hex(dark, 0.5)) }
        }
    }

    /// Rocks with weed growing up from them.
    private func reef(_ b: Brush, _ n: Double, _ main: UInt32, _ low: UInt32, _ up: Double, _ r: inout SeededRandom) {
        let p = CGMutablePath(), big = (16 + n * 9) * unit
        func y(_ x: Double) -> Double { height(x, n, up - 0.2, 0.42, 130) }
        p.addPath(hill(strip, y))
        along(big * 2.2, &r) { x, r in let s = big * r.next(0.6, 1.3); p.addEllipse(in: CGRect(x: x - s, y: y(x) - s * 0.6, width: s * 2, height: s * 1.8)) }
        fill(b, p, main, low, over: 0.6)
        let weed = CGColor.hex(grown(mix(main, 0x1F6B6A, 0.3)))
        along(150 * unit, &r) { x, r in
            for _ in 0..<3 {
                let x = x + r.next(-22, 22) * unit, foot = y(x) + 8, h = r.next(40, 95) * unit * (0.6 + n * 0.22), wave = r.next(0, 6)
                b.stroke(shape { p in for k in 0...14 { let q = Double(k) / 14; p.begin(k == 0, pt(x + sin(q * 7 + wave) * 6 * unit * q, foot - h * q)) } }, weed, (2 + n) * unit)
            }
        }
    }

    /// Open water up to the beach, with an island on it.
    private func sea(_ b: Brush, _ r: inout SeededRandom) {
        let line = tall * 0.42
        for (x, wide, high) in [(0.72, 240.0, 0.26), (0.84, 150, 0.17), (0.12, 120, 0.12)] {
            let half = wide * unit, at = size.width * x, h = tall * high
            fill(b, shape { p in
                p.move(to: pt(at - half, line + 10))
                for k in 0...30 { let q = Double(k) / 30; p.addLine(to: pt(at - half + half * 2 * q, line - h * pow(sin(q * .pi), 0.8) * (0.82 + 0.18 * sin(q * 11 + x * 9)))) }
                p.addLine(to: pt(at + half, line + 10)); p.closeSubpath()
            }, 0x5E9AA0, 0x86B8B4, over: 0.3)
        }
        let water = CGPath(rect: CGRect(x: -20, y: line, width: size.width + 40, height: strip - line + 20), transform: nil)
        let far = tone(0x2B82B0), near = tone(0x58B8C0)
        switch style {
        case .botanical: b.fill(water, [(0, .hex(far)), (1, .hex(near))], from: pt(0, line), to: pt(0, tall))
        case .paper, .pixel:
            b.fill(water, .hex(far))
            for i in 1...3 { fill(b, hill(strip) { x in line + (tall - line) * Double(i) * 0.25 + 3 * unit * sin(x / (24 * unit) + Double(i) * 2) }, mix(0x2B82B0, 0x58B8C0, Double(i) / 3), 0x58B8C0) }
        }
        // Closer waves are longer and further apart.
        for _ in 0..<Int(size.width / 9) {
            let q = r.next(), y = line + 4 + (tall - line) * q * q, long = (8 + 42 * q) * unit * r.next(0.5, 1.2), x = r.next(-20, size.width), shine = 1 - min(1, abs(x / size.width - 0.3) / 0.35)
            b.fill(CGPath(ellipseIn: CGRect(x: x, y: y, width: long, height: (0.8 + 1.8 * q) * unit), transform: nil), .hex(tone(0xDDF6F4), 0.14 + 0.3 * shine))
        }
    }

    // MARK: Pieces

    private func strip(from y: Double, high: Double, _ body: (Brush) -> Void) -> Piece? { picture(CGRect(x: 0, y: y, width: size.width, height: high), body) }

    /// Every pixel of the display, or whole blocks of them.
    private func picture(_ frame: CGRect, _ body: (Brush) -> Void) -> Piece? {
        let block = PlantPainter.block, scale = style == .pixel ? 1 / block : pixelsPerPoint
        return Self.draw(frame.size, scale: scale) { b in
            if style == .pixel { b.ctx.setShouldAntialias(false) }
            body(b)
        }.map { Piece(image: $0, frame: CGRect(x: frame.minX, y: frame.minY, width: Double($0.width) / scale, height: Double($0.height) / scale), blocky: style == .pixel) }
    }

    /// In memory of its own, which macOS gets back the moment the picture is let go of. The usual
    /// kind is kept for the next time, and tens of megabytes would still count as ours when it's off.
    private static func draw(_ size: CGSize, scale: Double, _ body: (Brush) -> Void) -> CGImage? {
        let w = Int((size.width * scale).rounded(.up)), h = Int((size.height * scale).rounded(.up)), bytes = w * h * 4
        guard bytes > 0, let memory = mmap(nil, bytes, PROT_READ | PROT_WRITE, MAP_ANON | MAP_PRIVATE, -1, 0), memory != MAP_FAILED else { return nil }
        guard let data = CGDataProvider(dataInfo: nil, data: memory, size: bytes, releaseData: { _, memory, bytes in munmap(UnsafeMutableRawPointer(mutating: memory), bytes) }) else { munmap(memory, bytes); return nil }
        guard let b = Brush(width: size.width, height: size.height, scale: scale, memory: memory), let space = b.ctx.colorSpace else { return nil }
        body(b); b.ctx.flush()
        return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: space, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                       provider: data, decode: nil, shouldInterpolate: true, intent: .defaultIntent)
    }
}

/// `t` of the way from one colour to another.
func mix(_ a: UInt32, _ b: UInt32, _ t: Double) -> UInt32 {
    [16, 8, 0].reduce(0) { all, s in
        let x = Double(a >> UInt32(s) & 255), y = Double(b >> UInt32(s) & 255)
        return all | UInt32((x + (y - x) * t).rounded()) << UInt32(s)
    }
}
private func parts(_ c: UInt32) -> (Double, Double, Double) { (Double(c >> 16 & 255), Double(c >> 8 & 255), Double(c & 255)) }
