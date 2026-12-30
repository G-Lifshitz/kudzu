import AppKit

/// An icon to stay clear of, and to land on if its outline is known. Frame is global, top-left origin.
struct BackdropIcon: Equatable {
    let id: String
    let frame: CGRect
    let shape: IconShape?
    static func == (a: BackdropIcon, b: BackdropIcon) -> Bool { a.id == b.id && a.frame == b.frame && a.shape === b.shape }
}

/// The scenery on one display: the ground, what stands on it and what moves about.
/// Still things are finished pictures. Moving things are animated by macOS, and
/// only while someone can see them.
final class Backdrop {
    let back = CALayer()    // behind the plants
    let front = CALayer()   // over the plants, under a bloom
    let scene: Scene, style: ArtStyle
    let size: CGSize, pixelsPerPoint: Double, garden: Garden
    private let floor: Double
    let ground = CALayer(), planted = CALayer()
    private let toppings = CALayer()
    private(set) var props: [(Prop, CALayer)] = []
    private var toppingLayers: [String: CALayer] = [:]
    private var icons: [String: BackdropIcon] = [:]
    private var depth: Double?, placed = false
    /// The ground without holes, and the icons it has holes for.
    private var wholeGround: CGImage?, holes: [CGRect] = []
    private(set) var moving: CALayer?
    var isMoving: Bool { moving != nil }

    /// What never stops by itself, what windows hide of it, and whether it's all asked to rest.
    private(set) var movers: [Mover] = [], cover = Cover(), napping = false

    // For playing with the ground, see BackdropTouch.swift.
    var sprouts: [(Garden.Sprout, CALayer)] = [], relics: [(Relic, CALayer)] = []
    private(set) var iconFrames: [CGRect] = []
    private(set) var rollerLayer: CALayer?
    var visitor: CALayer?
    var brushed = 0.0, partying = false

    // The time of day and the state of the Mac, see BackdropWorld.swift.
    let world: World, effects: Effects
    let stars = CAShapeLayer(), moon = CALayer(), owl = CALayer(), volcano = CALayer()
    var extras: [(x: Double, down: Double, layer: CALayer)] = [], webs: [CALayer] = [], snores: [CALayer] = []
    var sleeper: CALayer?
    private(set) var residents: Residents?
    /// See BackdropFinds.swift. `onFind` says whether it's a new one.
    var visit: Visit?, onFind: (Find) -> Bool = { _ in false }
    lazy var crumbs = BackdropPainter.crumbs(scene, style)

    /// `floor` is how high the Dock reaches, from the bottom of the screen.
    init(_ scene: Scene, _ style: ArtStyle, size: CGSize, floor: Double, pixelsPerPoint: Double, garden: Garden = Garden(), world: World = World(), effects: Effects = .all) {
        self.scene = scene; self.style = style; self.size = size; self.floor = floor; self.pixelsPerPoint = pixelsPerPoint; self.garden = garden; self.world = world.only(effects); self.effects = effects
        for l in [back, front, planted] { l.frame = CGRect(origin: .zero, size: size); l.masksToBounds = true }
        back.zPosition = -1; front.zPosition = 0.5
        for p in effects.contains(.props) ? BackdropPainter.props(scene) : [] {
            let l = CALayer()
            l.contents = lit(PixelArt.draw(width: p.width, height: p.height, origin: 0, style: style, scale: pixelsPerPoint) { p.draw($0, style) })
            l.transform = posture(props.count)
            l.anchorPoint = CGPoint(x: 0.5, y: 0)   // sways from the root
            back.addSublayer(l); props.append((p, l))
        }
        back.addSublayer(ground); back.addSublayer(planted); front.addSublayer(toppings)
        dressForWorld()
        // To find out what's cheaper: open … --args -attempt flat
        switch UserDefaults.standard.string(forKey: "attempt") {
        case "flat": for l in [back, toppings] { l.shouldRasterize = true; l.rasterizationScale = pixelsPerPoint }
        case "stars": stars.shouldRasterize = true; stars.rasterizationScale = pixelsPerPoint
        case "open": for l in [back, front, planted] { l.masksToBounds = false }
        default: break
        }
        if effects.contains(.residents) { residents = Residents(self) }
    }

    /// `place` turns a global frame into one on this display.
    func show(_ new: [BackdropIcon], place: (CGRect) -> CGRect) {
        let before = icons, was = standing
        icons = Dictionary(new.map { ($0.id, $0) }) { $1 }
        let frames = icons.mapValues { place($0.frame) }.filter { $0.value.intersects(back.bounds) }
        for (id, l) in toppingLayers where frames[id] == nil { l.removeFromSuperlayer(); toppingLayers[id] = nil }
        if effects.contains(.toppings), BackdropPainter.hasTopping(scene) {
            for (id, frame) in frames {
                guard let icon = icons[id], let shape = icon.shape else { continue }
                let zoom = frame.width / 64, pad = SnowPainter.padding * zoom, known = toppingLayers[id], layer = known ?? CALayer()
                layer.frame = frame.insetBy(dx: -pad, dy: -pad)
                if known == nil || before[id]?.shape !== icon.shape || before[id]?.frame.width != icon.frame.width {
                    layer.contents = BackdropPainter.topping(scene, shape, seed: stableHash(id), style: style, scale: zoom * pixelsPerPoint)
                }
                if known == nil { toppings.addSublayer(layer); toppingLayers[id] = layer }
            }
        }
        // Don't bury the names under the lowest icons; they take about 40 points.
        let room = clamp(frames.values.map { Double($0.minY) - 40 - floor }.min() ?? .infinity, 6, 44)
        if room != depth {
            depth = room
            let height = floor + room + BackdropPainter.headroom
            ground.frame = CGRect(x: 0, y: 0, width: size.width, height: height)
            if effects.contains(.hills) { wholeGround = lit(BackdropPainter.ground(scene, width: size.width, height: height, depth: room, style: style, scale: pixelsPerPoint)) }
            ground.contents = wholeGround; holes = []
        }
        // Only where it covers the icon or the first line of its name.
        let buried = frames.values.filter { f in
            let top: Double = max(surface(Double(f.minX)), surface(Double(f.midX)), surface(Double(f.maxX)))
            return Double(f.minY) - 18 < top
        }.sorted { $0.minX < $1.minX }
        if buried != holes { holes = buried; ground.contents = groundWithHoles() }
        let now = Array(frames.values).sorted { ($0.minX, $0.minY) < ($1.minX, $1.minY) }
        guard now != iconFrames || !placed else { return }
        iconFrames = now; placed = true
        placeProps(avoiding: iconFrames)
        showSprouts(); showRelics()
        placeWorld()
        residents?.place()
        placeVisit()
        // Smoke, snores and whatever rolls by belong to things that aren't there any more.
        if isMoving, was != standing { setMoving(false); setMoving(true) }
    }

    /// The ground can't go lower than the Dock, but an icon can be dropped there. It's
    /// left out around those and their names, or nobody would find them again.
    private func groundWithHoles() -> CGImage? {
        guard !holes.isEmpty, let wholeGround, let b = Brush(width: Double(ground.frame.width), height: Double(ground.frame.height), scale: pixelsPerPoint) else { return wholeGround }
        let height = Double(ground.frame.height)
        b.draw(wholeGround, x: 0, y: 0, width: Double(ground.frame.width), height: height)
        b.ctx.setBlendMode(.destinationOut)
        if style != .pixel { b.ctx.setShadow(offset: .zero, blur: 7 * pixelsPerPoint, color: .rgb(0, 0, 0, 1)) }
        for f in holes {
            let top = height - Double(f.maxY) - 6, side = 16.0
            // Past the bottom, so that only the top has corners.
            let hole = CGRect(x: Double(f.minX) - side, y: top, width: Double(f.width) + side * 2, height: height - top + 30)
            b.fill(CGPath(roundedRect: hole, cornerWidth: style == .pixel ? 0 : 14, cornerHeight: style == .pixel ? 0 : 14, transform: nil), .rgb(0, 0, 0, 1))
        }
        return b.image
    }

    /// Where the things are that something moving starts from.
    private var standing: [CGRect] {
        [CGRect(x: 0, y: surface(0), width: 0, height: 0)] + [sleeper, volcano, owl.superlayer].map { $0.map { $0.isHidden ? .zero : $0.frame } ?? .zero }
    }

    /// How high the front hill, or the highest one, is at `x` from the bottom of the screen.
    func surface(_ x: Double, highest: Bool = false) -> Double {
        let depth = depth ?? 0
        return floor + depth + BackdropPainter.headroom
            - (highest ? BackdropPainter.horizon(x, depth: depth) : BackdropPainter.surface(x, depth: depth))
    }

    /// Stretches of ground with no icon or name in the way, for whoever walks there.
    func spans() -> [ClosedRange<Double>] {
        let taken = iconFrames.map { $0.insetBy(dx: -8, dy: -38) }, end = size.width - 34
        var list: [ClosedRange<Double>] = [], from: Double?
        for x in Swift.stride(from: 34.0, through: end, by: 8) {
            let free = !taken.contains { $0.intersects(CGRect(x: x - 28, y: surface(x) - 16, width: 56, height: 66)) }
            if free, from == nil { from = x }
            if let start = from, !free || x + 8 > end { if x - start >= 24 { list.append(start...(free ? x : x - 8)) }; from = nil }
        }
        return list
    }

    /// Everything stands wherever there's no icon, or stays away.
    private func placeProps(avoiding frames: [CGRect]) {
        var taken = frames.map { $0.insetBy(dx: -30, dy: -44) }
        for (p, layer) in props {
            let spot = p.spots.map { q -> CGRect in
                let x = size.width * q
                return CGRect(x: x - p.width / 2, y: surface(x, highest: true) - 9, width: p.width, height: p.height)
            }.first { spot in !taken.contains { $0.intersects(spot) } }
            layer.isHidden = spot == nil
            if let spot { layer.bounds = CGRect(origin: .zero, size: spot.size); layer.position = pt(spot.midX, spot.minY); taken.append(spot) }
        }
    }

    // MARK: Moving

    func setMoving(_ on: Bool) {
        residents?.setMoving(on && !world.hot)
        liven(on && !napping)
        guard on != (moving != nil) else { return }
        guard on else { moving?.removeFromSuperlayer(); moving = nil; movers = []; rollerLayer = nil; snores = []; owl.sublayers?.forEach { $0.removeFromSuperlayer() }; return }
        let all = CALayer()
        all.frame = front.bounds
        // A Mac that's hot or working hard gets a mostly still picture.
        if !world.hot, effects.contains(.drift) { drift(in: all) }
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0; fade.duration = 1.2
        all.add(fade, forKey: "fade")
        addCreatures(to: all)
        if !world.hot { switch scene {
        case .jungle, .forest, .spring, .summer, .autumn: if effects.contains(.fireflies), world.light == .dusk || isNight { fireflies(in: all) }
        case .ocean where effects.contains(.fish):
            for (i, kind) in OceanPainter.Fish.allCases.enumerated() { all.addSublayer(fish(kind, i)) }
        default: break
        } }
        if !world.hot, effects.contains(.roller), scene == .desert || scene == .summer { all.addSublayer(roller()) }
        front.insertSublayer(all, at: 0)
        moving = all
        settleDown()
    }

    /// Whatever is hidden rests, and so does everything when `napping`.
    func rest(behind cover: Cover, napping: Bool) {
        guard cover != self.cover || napping != self.napping else { return }
        let slept = self.napping
        self.cover = cover; self.napping = napping
        if napping != slept { liven(isMoving && !napping) }
        settleDown()
    }

    private func settleDown() {
        for m in movers { m.layer.rest((m.apart && napping) || !m.trail.contains { shows($0) >= m.least }, fading: m.fades) }
        moving?.rest(napping, fading: true)
        residents?.wake()
    }

    /// How much of a place on this display isn't behind a window.
    func shows(_ r: CGRect) -> Double { cover.shows(r, of: back.bounds) }

    func addMover(_ m: Mover) { movers.append(m) }

    /// Something in the air. Nobody misses it in front of the ground, which is all there is to see
    /// beside the Dock under a large window.
    func addFloater(_ l: CALayer, _ way: [CGPoint]) {
        let sky = Mover.trail(way, l.bounds.size).filter { Double($0.minY) > surface(clamp($0.midX, 0, size.width)) }
        movers.append(Mover(layer: l, trail: sky, least: 0.2, fades: true))
    }

    /// Every bit loops from one edge to the other, each at its own point on the way,
    /// so the air is full from the first moment.
    private func drift(in all: CALayer) {
        var r = SeededRandom(UInt32.random(in: 1...9999))
        let up = scene == .ocean, sway = scene == .autumn ? 60.0 : 24.0
        for d in BackdropPainter.drifts(scene, style) {
            for _ in 0..<max(1, Int(d.rate * size.width / 1500 * size.height / d.speed)) {
                let l = CALayer(), side = d.size * r.next(0.7, 1.3), x = r.next(0, size.width), lean = r.next(-60, 60), wave = r.next(0, 6)
                l.contents = d.picture
                if style == .pixel { l.magnificationFilter = .nearest }
                l.bounds = CGRect(x: 0, y: 0, width: side, height: side)
                l.opacity = Float(d.alpha)
                l.position = CGPoint(x: -100, y: -100)
                let low = up ? floor : -20, high = size.height + 20
                let way = (0...16).map { k -> CGPoint in
                    let q = Double(k) / 16
                    return pt(x + lean * q + sin(q * 12 + wave) * sway / 2, up ? low + (high - low) * q : high - (high - low) * q)
                }
                addFloater(l, way)
                forever(l, way, seconds: (high - low) / (d.speed * r.next(0.8, 1.25)), startingAt: r.next())
                if style != .pixel, !up {
                    let spin = CABasicAnimation(keyPath: "transform.rotation.z")
                    spin.byValue = r.pick([-2, 2]) * Double.pi; spin.duration = r.next(5, 12); spin.repeatCount = .infinity; spin.slowly(Pace.floating)
                    l.add(spin, forKey: "spin")
                }
                all.addSublayer(l)
            }
        }
    }

    /// Each one glows up, wanders a little and fades, then does it again somewhere else. Not an
    /// emitter: macOS redraws those as often as the display can.
    private func fireflies(in all: CALayer) {
        let picture = BackdropPainter.firefly(style), life = 6.0, lives = 9
        for i in 0..<max(2, Int(9.6 * size.width / 1500)) {
            let l = CALayer(), side = Double.random(in: 10...22)
            l.contents = picture; l.bounds = CGRect(x: 0, y: 0, width: side, height: side); l.opacity = 0; l.position = pt(-200, -200)
            var way: [CGPoint] = [], times: [NSNumber] = [], light: [Double] = [], beats: [NSNumber] = []
            for n in 0..<lives {
                let a = pt(.random(in: 0...size.width), floor + .random(in: 0...size.height * 0.4)), turn = Double.random(in: 0...2 * .pi), far = Double.random(in: 4...20) * life
                let end = pt(a.x + cos(turn) * far, a.y + sin(turn) * far), low = { (p: CGPoint) in Double(max(p.y, self.surface(clamp(p.x, 0, self.size.width)) + side)) }
                way += [pt(a.x, low(a)), pt(end.x, low(end))]; light += [0, 0.9, 0]
                let from = Double(n), step = 1 / Double(lives)
                times += [from * step, (from + 0.999) * step].map { NSNumber(value: $0) }
                beats += [from * step, (from + 0.08) * step, (from + 0.95) * step].map { NSNumber(value: $0) }
            }
            let move = CAKeyframeAnimation(keyPath: "position"), glow = CAKeyframeAnimation(keyPath: "opacity"), g = CAAnimationGroup()
            move.values = way; move.keyTimes = times; glow.values = light; glow.keyTimes = beats
            g.animations = [move, glow]; g.duration = life * Double(lives); g.repeatCount = .infinity; g.timeOffset = life * (Double(i) * 1.37 + .random(in: 0...0.3)); g.slowly(Pace.floating)
            l.add(g, forKey: "loop"); all.addSublayer(l)
            // Only the parts of its way it can be seen on, not the hops in the dark.
            movers.append(Mover(layer: l, trail: stride(from: 0, to: way.count, by: 2).flatMap { Mover.trail([way[$0], way[$0 + 1]], l.bounds.size) }))
        }
    }

    private func forever(_ layer: CALayer, _ way: [CGPoint], seconds: Double, startingAt q: Double, redraws: Double = Pace.floating) {
        let a = CAKeyframeAnimation(keyPath: "position")
        a.path = shape { p in for (k, q) in way.enumerated() { p.begin(k == 0, q) } }; a.calculationMode = .paced; a.duration = seconds; a.repeatCount = .infinity
        a.timeOffset = seconds * q; a.slowly(redraws)
        layer.add(a, forKey: "path")
    }

    private func fish(_ kind: OceanPainter.Fish, _ i: Int) -> CALayer {
        let l = CALayer(), zoom = [1.15, 1.5, 0.9][i], right = i == 1, y = size.height * [0.3, 0.55, 0.78][i]
        l.contents = lit(BackdropPainter.fish(kind, style, scale: zoom * pixelsPerPoint))
        l.bounds = CGRect(x: 0, y: 0, width: 40 * zoom, height: 32 * zoom)
        if right { l.transform = CATransform3DMakeScale(-1, 1, 1) }
        l.position = CGPoint(x: -200, y: 0)
        // Starts and ends well off the screen, so it's sometimes away.
        let way = (0...60).map { k -> CGPoint in
            let q = Double(k) / 60, x = -300 + (size.width + 600) * (right ? q : 1 - q)
            return pt(x, y + sin(q * 11 + Double(i)) * 26)
        }
        movers.append(Mover(layer: l, trail: Mover.trail(way, l.bounds.size)))
        forever(l, way, seconds: [62, 48, 80][i], startingAt: [0.35, 0.6, 0.2][i])
        return l
    }

    private func roller() -> CALayer {
        let l = CALayer(), r = 21.0, wide: Double = 32 * r / 13
        l.contents = lit(BackdropPainter.roller(scene, style, scale: r / 13 * pixelsPerPoint))
        l.bounds = CGRect(x: 0, y: 0, width: wide, height: wide)
        l.position = CGPoint(x: -200, y: 0)
        let from = -300.0, length: Double = size.width + 1200, seconds = 34.0
        let way = (0...240).map { k -> CGPoint in
            let x: Double = from + length * (Double(k) / 240)
            return pt(x, surface(clamp(x, 0, size.width)) + r - 5 + abs(sin(x * 0.012)) * 26)
        }
        movers.append(Mover(layer: l, trail: Mover.trail(way, l.bounds.size), least: 0.5, fades: true))
        forever(l, way, seconds: seconds, startingAt: 0.25, redraws: Pace.calm)
        let spin = CABasicAnimation(keyPath: "transform.rotation.z")
        spin.byValue = -2 * Double.pi; spin.duration = 2 * .pi * r / (length / seconds) * 1.3; spin.repeatCount = .infinity; spin.slowly()
        l.add(spin, forKey: "spin")
        rollerLayer = l
        return l
    }
}
