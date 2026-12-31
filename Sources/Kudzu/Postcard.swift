import AppKit
import ImageIO

/// One overgrown display as a picture to share. It's drawn from scratch rather than
/// captured, and is never told a file's name, so it can't give one away.
struct Postcard {
    struct Icon {
        let what: StandIn
        /// On this display, from its top left.
        let frame: CGRect
        /// nil if nothing grows there.
        let days: Int?
        let seed: UInt32
    }

    let size: CGSize
    let icons: [Icon]
    let scene: Scene, style: ArtStyle, world: World, effects: Effects
    var garden = Garden()
    /// The scenic background instead of a plain sky, as on the desktop.
    var scenic = false
    /// Instead of either.
    var wallpaper: CGImage?
    /// Written underneath, where it can't cover anything.
    var caption: String?

    /// Big enough for any screen it's likely to be looked at on.
    static let widest = 2560.0

    func image(pixelsPerPoint: Double = 2) -> CGImage? {
        let w = size.width, h = size.height, scale = min(pixelsPerPoint, Self.widest / w)
        let strip = caption == nil ? 0 : (w * 0.042).rounded()
        guard let b = Brush(width: w, height: h + strip, scale: scale) else { return nil }
        let world = world.only(effects)

        var looks: [StandIn: StandIn.Look] = [:]
        for what in Set(icons.map(\.what)) { looks[what] = what.look() }
        let stage = Backdrop(scene, style, size: size, floor: 0, pixelsPerPoint: scale, garden: garden, world: world, effects: effects)
        // Frames here count from the top, a backdrop's from the bottom.
        stage.show(icons.enumerated().map { i, icon in BackdropIcon(id: "\(i)", frame: icon.frame, shape: looks[icon.what]?.shape) }) {
            CGRect(x: $0.minX, y: h - $0.maxY, width: $0.width, height: $0.height)
        }

        b.isolated {
            b.ctx.clip(to: CGRect(x: 0, y: 0, width: w, height: h))
            background(b, world, scale)
            paint(stage.back, b)
            for icon in icons { looks[icon.what].map { b.draw($0.image, x: icon.frame.minX, y: icon.frame.minY, width: icon.frame.width, height: icon.frame.height) } }
            if effects.contains(.vines) { creepers(b, scale, looks) }
            for icon in icons { looks[icon.what].map { draw(icon, $0, b, scale) } }
            paint(stage.front, b)
            if !world.hot, !world.thirsty { air(b, stage, scale) }
        }
        if let caption { sign(b, caption, CGRect(x: 0, y: h, width: w, height: strip)) }
        return b.image
    }

    private func background(_ b: Brush, _ world: World, _ scale: Double) {
        let w = size.width, h = size.height
        guard let wallpaper else {
            // It has a night of its own.
            if scenic { return Vista(scene: scene, style: style, size: size, pixelsPerPoint: scale, light: world.light, thirsty: world.thirsty).paint(b) }
            BackdropPainter.sky(b, scene, width: w, height: h)
            // The scenery only dims what's there, for a wallpaper's sake. A bare sky goes properly dark.
            if world.light == .night, effects.contains(.darkness) { b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: w, height: h), transform: nil), .hex(0x081026, 0.62)) }
            return
        }
        // Fills the screen, like macOS does.
        let fit = max(w / Double(wallpaper.width), h / Double(wallpaper.height))
        let wide = Double(wallpaper.width) * fit, high = Double(wallpaper.height) * fit
        b.draw(wallpaper, x: (w - wide) / 2, y: (h - high) / 2, width: wide, height: high)
    }

    private func paint(_ layer: CALayer, _ b: Brush) {
        b.isolated {
            b.ctx.translateBy(x: 0, y: size.height); b.ctx.scaleBy(x: 1, y: -1)
            layer.render(in: b.ctx)
        }
    }

    /// There are no names here, but they stay out of where those would be.
    private func creepers(_ b: Brush, _ scale: Double, _ looks: [StandIn: StandIn.Look]) {
        let spots = icons.enumerated().map { i, icon -> Creepers.Spot in
            let edges = looks[icon.what].map { $0.shape.left...max($0.shape.left, $0.shape.right) } ?? 0...64
            return Creepers.Spot(id: "\(i)", frame: icon.frame, name: NameTag().place(nil, icon.frame), days: icon.days, seed: icon.seed, edges: edges)
        }
        for v in Creepers.grow(spots, in: size) {
            let r = v.bounds
            if let art = CreeperPainter.image(v, scene: scene, style: style, scale: scale) { b.draw(art, x: r.minX, y: r.minY, width: Double(art.width) / scale, height: Double(art.height) / scale) }
        }
    }

    /// What grows on it.
    private func draw(_ icon: Icon, _ look: StandIn.Look, _ b: Brush, _ scale: Double) {
        let f = icon.frame, zoom = f.width / 64, pad = PlantPainter.padding * zoom
        guard let days = icon.days, effects.contains(.growth) else { return }
        let plant = Plant(seed: icon.seed, shape: look.shape)
        // Whole pixels, or the edges of the drawing show as faint lines.
        let fine = (zoom * scale).rounded(.up)
        guard let art = PlantPainter.image(plant, days: days, style: style, scene: scene, scale: fine) else { return }
        b.draw(art, x: f.minX - pad, y: f.minY - pad, size: PlantPainter.box * zoom)
    }

    /// Whatever would be flying, falling or swimming about, caught at one moment.
    private func air(_ b: Brush, _ stage: Backdrop, _ scale: Double) {
        let w = size.width, h = size.height
        var r = SeededRandom(7)
        func put(_ image: CGImage?, _ x: Double, _ y: Double, _ width: Double, _ height: Double, alpha: Double = 1) {
            guard let image else { return }
            b.isolated { b.ctx.setAlpha(alpha); b.draw(image, x: x - width / 2, y: y - height / 2, width: width, height: height) }
        }
        if effects.contains(.drift) {
            for d in BackdropPainter.drifts(scene, style) {
                let many: Double = d.rate * w / 1500 * h / d.speed
                for _ in 0..<max(1, Int(many)) {
                    let side = d.size * r.next(0.7, 1.3)
                    put(d.picture, r.next(0, w), r.next(0, h), side, side, alpha: d.alpha)
                }
            }
        }
        if effects.contains(.fish), scene == .ocean {
            for (i, kind) in OceanPainter.Fish.allCases.enumerated() {
                let zoom = [1.15, 1.5, 0.9][i], x = w * [0.62, 0.4, 0.78][i], y = h * [0.7, 0.45, 0.22][i]
                put(stage.lit(BackdropPainter.fish(kind, style, scale: zoom * scale)), x, y, 40 * zoom, 32 * zoom)
            }
        }
        let light = world.only(effects).light, dark = light == .night || light == .dusk
        if effects.contains(.fireflies), dark, Effect.fireflies.name(in: scene) != nil {
            let glow = BackdropPainter.firefly(style)
            for _ in 0..<max(4, Int(w / 90)) { put(glow, r.next(0, w), h * r.next(0.55, 0.93), 11, 11, alpha: r.next(0.5, 1)) }
        }
        if effects.contains(.butterflies), !dark, Effect.butterflies.name(in: scene) != nil {
            for (i, x) in [0.24, 0.55, 0.71].enumerated() {
                put(stage.lit(WorldPainter.butterfly(i, style: style, scale: scale)), w * x, h - stage.surface(w * x) - 80 - Double(i) * 40, 22, 22)
            }
        }
    }

    private func sign(_ b: Brush, _ caption: String, _ strip: CGRect) {
        b.fill(CGPath(rect: strip, transform: nil), .hex(0x16291F))
        let margin = strip.height * 0.6
        func write(_ text: String, _ weight: NSFont.Weight, _ color: NSColor, right: Bool) {
            let font = NSFont.systemFont(ofSize: strip.height * 0.4, weight: weight)
            let line = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color]), wide = line.size()
            NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
            NSGraphicsContext.current = NSGraphicsContext(cgContext: b.ctx, flipped: true)
            line.draw(at: NSPoint(x: right ? strip.maxX - margin - wide.width : margin, y: strip.midY - wide.height / 2))
        }
        write(caption, .medium, .white, right: false)
        write("Kudzu", .bold, NSColor(srgbRed: 0.62, green: 0.85, blue: 0.55, alpha: 1), right: true)
    }
}

enum Wallpaper {
    /// nil if macOS won't say, or it's something that can't be read, like a moving one.
    static func image(for screen: NSScreen) -> CGImage? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen), let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: 3200]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}

extension Postcard {
    /// How bad it is, in a line.
    static func caption(ages: [Int]) -> String {
        let old = ages.filter { Stage(idle: Double($0) * 86_400) > .fresh }
        guard !ages.isEmpty else { return "Not a single file on my desktop" }
        guard let oldest = old.max() else { return "Nothing overgrown on my desktop" }
        let years = oldest / 365
        let long = years >= 2 ? "\(years) years" : years == 1 ? "over a year" : "\(oldest) days"
        let share = ages.count == 1 ? "The only file on my desktop is overgrown" : "\(old.count) of \(ages.count) files on my desktop \(old.count == 1 ? "is" : "are") overgrown"
        return "\(share). \(old.count == 1 ? "It's been" : "The oldest has been") ignored for \(long)."
    }
}
