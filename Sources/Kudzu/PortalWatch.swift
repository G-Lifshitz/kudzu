import AppKit

/// Now and then something steps out of the portal. The dispenser, or the dog, sees to it.
final class PortalWatch: GameStage {
    typealias Monster = BlocksPainter.Monster
    typealias Stride = BlocksPainter.Stride

    /// The one that's out. There's never more than one.
    let mob = CALayer()
    private let body = CALayer()
    private(set) var kind = Monster.grumble
    private var part = GamePart()
    /// Goes round inside the portal, over the picture that's part of it.
    let swirl = CALayer()
    private(set) var dispenser: CALayer?
    private var looks: [Monster: [Stride: CGImage]] = [:]
    private var turns: [CGImage] = []
    /// Where the portal is, how far they may go, and which way that is.
    private var door = 0.0, end = 0.0, way = 1.0, open = false
    private var clocks: [DispatchWorkItem] = []

    private var portal: CALayer? { home?.props.first?.1 }

    override init(_ home: Backdrop) {
        super.init(home)
        let scale = home.pixelsPerPoint, style = home.style, size = BlocksPainter.portalSize
        turns = (0..<BlocksPainter.turns).compactMap { i in PixelArt.draw(width: size.width, height: size.height, origin: 0, style: style, scale: max(1, scale / 2), colors: PixelArt.games) { b in Self.inside(b, i, style) } }
        // The stones around it stay where they are, so only the middle is ever replaced.
        swirl.contents = turns.first; swirl.magnificationFilter = .nearest
        portal?.addSublayer(swirl)
        for m in Monster.allCases { for s in Stride.allCases { looks[m, default: [:]][s] = visible(BlocksPainter.monster(m, s, style: style, scale: scale)) } }
        for l in [mob, body] { l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(origin: .zero, size: BlocksPainter.monsterSize) }
        body.position = pt(BlocksPainter.monsterSize.width / 2, 0); mob.zPosition = 12; mob.opacity = 0
        mob.addSublayer(body); home.planted.addSublayer(mob)
        if home.effects.contains(.dispenser) {
            let picture = PixelArt.draw(width: 60, height: 54, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in b.ctx.translateBy(x: 32, y: 49); BlocksPainter.dispenser(b, style) }
            dispenser = addPiece(picture, CGSize(width: 60, height: 54), z: 11)
            dispenser?.anchorPoint = CGPoint(x: 32 / 60.0, y: 0)
        }
    }

    deinit { clocks.forEach { $0.cancel() } }

    private static func inside(_ b: Brush, _ turn: Int, _ style: ArtStyle) { BlocksPainter.swirl(b, turn, style) }

    /// At night it's lit by the portal a little, or nobody would see it.
    private func visible(_ image: CGImage?) -> CGImage? {
        guard let home, home.isNight, let image, let dark = home.lit(image), let b = Brush(width: Double(image.width), height: Double(image.height), scale: 1) else { return home?.lit(image) }
        let w = Double(image.width), h = Double(image.height)
        b.draw(dark, x: 0, y: 0, width: w, height: h)
        b.ctx.setBlendMode(.sourceAtop); b.ctx.setAlpha(0.6); b.draw(image, x: 0, y: 0, width: w, height: h)
        return b.image
    }

    // MARK: Where it all is

    override func arrange() {
        let size = BlocksPainter.portalSize
        open = false
        defer { dispenser?.isHidden = !open; settle() }
        guard let home, let portal, !portal.isHidden else { return }
        swirl.frame = CGRect(x: 24, y: portal.bounds.height - 22 - size.height, width: size.width, height: size.height)
        door = Double(portal.position.x)
        way = door < home.size.width / 2 ? 1 : -1
        guard let span = home.spans().min(by: { gap($0) < gap($1) }), gap(span) < 40 else { return }
        let far: Double = way > 0 ? span.upperBound : span.lowerBound, room = (far - door) * way
        guard room >= 210 else { return }
        open = true
        end = door + way * min(room - 14, 340)
        // Not on top of whoever sleeps there.
        if let s = home.sleeper.map({ Double($0.position.x) }), abs(end - s) < 64 { end = abs(s - door) > 270 ? s - way * 64 : s + way * 64 }
        dispenser?.position = spot(end, down: 11)
        // It looks at the portal.
        dispenser?.transform = CATransform3DMakeScale(way, 1, 1)
    }
    private func gap(_ s: ClosedRange<Double>) -> Double { s.contains(door) ? 0 : min(abs(s.lowerBound - door), abs(s.upperBound - door)) }

    override func settle() {
        clocks.forEach { $0.cancel() }; clocks = []
        [mob, body, dispenser].forEach { $0?.removeAllAnimations() }
        part = GamePart(); mob.opacity = 0
    }

    override func setMoving(_ on: Bool) {
        super.setMoving(on)
        guard on else { return swirl.removeAnimation(forKey: "turn") }
        guard swirl.animation(forKey: "turn") == nil, turns.count > 1 else { return }
        let a = CAKeyframeAnimation(keyPath: "contents")
        a.values = turns; a.calculationMode = .discrete; a.duration = Double(turns.count) * 0.45; a.repeatCount = .infinity
        swirl.add(a, forKey: "turn")
    }

    // MARK: Writing a scene

    private func show(_ s: Stride, _ t: Double) { part.show(looks[kind]?[s], at: t) }

    /// Out of the swirl and down onto the ground. Returns when it can go on.
    private func stepOut(_ t: Double) -> Double {
        let foot = spot(door + way * 26), sill = pt(door, foot.y + 26)
        part.face(right: way > 0, at: 0); show(.left, 0)
        part.fade(to: 0, at: t); part.be(sill, at: t)
        part.fade(to: 1, at: t + 0.45); part.be(sill, at: t + 0.6)
        for i in 1...6 { let q = Double(i) / 6; part.be(pt(sill.x + (foot.x - sill.x) * q, sill.y + (foot.y - sill.y) * q + 34 * q * (1 - q)), at: t + 0.6 + 0.42 * q) }
        show(.right, t + 0.6); show(.left, t + 1.02)
        for i in 0..<5 {   // a few sparks come along
            let a = Double(i) * 1.3
            send(spark, CGSize(width: 5, height: 5), at: t + 0.2 + Double(i) * 0.06, for: 0.8, way: [pt(door, sill.y + 24), pt(door + cos(a) * 46, sill.y + 30 + sin(a) * 34)], fade: [0, 1, 0])
        }
        return t + 1.15
    }

    /// Stomps from one place to another, a step at a time.
    private func stomp(_ from: Double, _ to: Double, _ t: Double, speed: Double = 38) -> Double {
        let long = abs(to - from), beat = kind == .stilts ? 0.3 : 0.2, seconds = max(0.05, long / speed), n = max(1, Int(seconds / beat))
        part.face(right: to > from, at: t)
        for i in 0...n {
            let q = Double(i) / Double(n), p = spot(from + (to - from) * q), s = t + seconds * q
            part.be(p, at: s)
            guard i < n else { continue }
            show(i % 2 == 0 ? .right : .left, s); part.be(pt(p.x, p.y + 3), at: s + seconds / Double(n) * 0.5)
        }
        show(.left, t + seconds)
        return t + seconds
    }

    private func hopHome(_ from: Double, _ t: Double, speed: Double) -> Double {
        let near = door + way * 26, there = stomp(from, near, t, speed: speed), foot = spot(near)
        for i in 1...6 { let q = Double(i) / 6; part.be(pt(foot.x + (door - near) * q, foot.y + 26 * q + 30 * q * (1 - q)), at: there + 0.4 * q) }
        part.fade(to: 1, at: there + 0.35); part.fade(to: 0, at: there + 0.7)
        return there + 0.8
    }

    /// Flies there from the dispenser so that it lands at `t`.
    private func shoot(_ what: CGImage?, _ size: CGSize, landing t: Double, at goal: CGPoint, spin: Double = 0) {
        guard let d = dispenser else { return }
        let from = pt(d.position.x + way * BlocksPainter.spout.x, d.position.y + 5 + BlocksPainter.spout.y), far = abs(goal.x - from.x), fly = max(0.1, far / 430), rise = far * 0.05
        // Pointing left as drawn.
        send(what, size, at: t - fly, for: fly, way: (0...8).map { let q = Double($0) / 8; return pt(from.x + (goal.x - from.x) * q, from.y + (goal.y - from.y) * q + rise * 4 * q * (1 - q)) }, fade: [1, 1], turn: way > 0 ? 0 : .pi, spin: spin)
        send(puff, CGSize(width: 14, height: 14), at: t - fly, for: 0.5, way: [from, pt(from.x - way * 14, from.y + 5)], fade: [0.8, 0.5, 0], grow: [0.5, 1.3])
        let kick = CAKeyframeAnimation(keyPath: "position.x")
        kick.isAdditive = true; kick.values = [0, way * 3, 0]; kick.duration = 0.22; kick.beginTime = CACurrentMediaTime() + t - fly
        d.add(kick, forKey: "kick\(t)")
    }

    private func shootArrow(landing t: Double, at goal: CGPoint) { shoot(arrow, CGSize(width: 30, height: 15), landing: t, at: goal) }

    /// Nothing left of it but cubes, and something it carried.
    private func pop(_ x: Double, _ t: Double, at height: Double? = nil) {
        let p = spot(x), y = height ?? p.y
        part.fade(to: 1, at: max(0, t - 0.01)); part.fade(to: 0, at: t)
        for i in 0..<12 {
            let dx = Double.random(in: -58...58), up = Double.random(in: 26...78), side = Double.random(in: 5...9)
            send(cubes[kind]?[i % 3], CGSize(width: side, height: side), at: t, for: .random(in: 0.75...1.05), way: (0...8).map { let q = Double($0) / 8; return pt(p.x + dx * q, y + 22 + up * 4 * q * (1 - q) - 20 * q) }, fade: [1, 1, 1, 0], spin: .random(in: -6...6))
        }
        for i in 0..<2 { send(puff, CGSize(width: 34, height: 34), at: t, for: 0.6, way: [pt(p.x + Double(i * 14 - 7), y + 20), pt(p.x + Double(i * 22 - 11), y + 32)], fade: [0.8, 0.6, 0], grow: [0.4, 1.1]) }
        // What it carried hops once and glitters for a moment.
        let ground = p.y + 8
        send(gem, CGSize(width: 12, height: 12), at: t + 0.05, for: 2, way: (0...16).map { let q = Double($0) / 16; return pt(p.x - way * 16 * min(1, q * 2.4), ground + (q < 0.42 ? 34 * sin(q / 0.42 * .pi) : 0) + (y - p.y) * max(0, 1 - q * 2.4)) }, fade: [1, 1, 1, 1, 0])
        clock(t + 0.4) { me in me.home?.residents?.drop(from: pt(p.x + me.way * 14, p.y + 40)) }
    }

    private func clock(_ seconds: Double, _ body: @escaping (PortalWatch) -> Void) {
        let work = DispatchWorkItem { [weak self] in if let self, self.isMoving { body(self) } }
        clocks.append(work)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func play(_ long: Double) -> Double { part.play(on: mob, body: body, long: long); return long }

    // MARK: Scenes

    override func pause() -> Double { .random(in: 7...20) }

    override func act() -> Double? {
        guard open else { return nil }
        kind = Monster.allCases.randomElement() ?? .grumble
        let dog = home?.residents?.canChase(door + (end - door) * 0.45) == true, luck = Double.random(in: 0..<1)
        if dog, luck < (dispenser == nil ? 0.5 : 0.25) { return seenOff() }
        guard dispenser != nil else { return wander() }
        return luck < 0.84 ? shot() : luck < 0.92 ? gift() : wander()
    }

    /// Gets as far as the arrows let it.
    private func shot() -> Double {
        var t = stepOut(0.1), x = door + way * 26
        let hits = kind == .stilts ? 1 : 2, goal = x + (end - way * 120 - x) * .random(in: 0.7...1), leg = (goal - x) / Double(hits + 1)
        if Bool.random() {   // the first one is a warning
            let near = pt(x + way * 74, spot(x + way * 74).y + 9)
            shootArrow(landing: t + 0.7, at: near)
            send(arrow, CGSize(width: 30, height: 15), at: t + 0.7, for: 1.5, way: [near], fade: [1, 1, 0], turn: way > 0 ? 0.35 : .pi - 0.35)
        }
        t = stomp(x, x + leg, t); x += leg
        for i in 0..<hits {
            let there = stomp(x, x + leg, t); x += leg; t = there
            shootArrow(landing: t, at: pt(x + way * 9, spot(x).y + 21))
            show(.hit, t)
            guard i < hits - 1 else { pop(x, t + 0.14); break }
            let back = x - way * 12, p = spot(back)
            part.be(pt(p.x, p.y + 7), at: t + 0.12); part.be(p, at: t + 0.24); x = back; t += 0.5; show(.left, t)
        }
        return play(t + 2.4)
    }

    /// The dog has had enough of this.
    private func seenOff() -> Double {
        let t = stepOut(0.1), from = door + way * 26, x = door + (end - door) * 0.45, there = stomp(from, x, t), call = max(0.2, there - 0.6)
        clock(call) { me in me.home?.residents?.chase(x) }
        let fright = there + 1.1, p = spot(x)
        show(.hit, fright)
        for i in 1...4 { let q = Double(i) / 4; part.be(pt(p.x, p.y + 60 * q * (1 - q)), at: fright + 0.35 * q) }
        part.be(p, at: fright)
        return play(hopHome(x, fright + 0.45, speed: 135) + 0.2)
    }

    /// Out for a look, and back in.
    private func wander() -> Double {
        let t = stepOut(0.1), from = door + way * 26, x = door + (end - door) * .random(in: 0.3...0.5)
        var there = stomp(from, x, t)
        for k in 0..<3 { there += 0.9; part.face(right: (way > 0) == (k % 2 == 1), at: there) }
        part.be(spot(x), at: there + 0.6)
        return play(hopHome(x, there + 0.7, speed: 46) + 0.2)
    }

    /// Someone loaded the dispenser with flowers.
    private func gift() -> Double {
        let t = stepOut(0.1), from = door + way * 26, x = door + (end - door) * 0.4, there = stomp(from, x, t), p = spot(x), hand = pt(p.x + way * 16, p.y + 16)
        shoot(flower, CGSize(width: 22, height: 22), landing: there + 0.6, at: hand, spin: way * 2 * .pi)
        let glad = there + 0.8
        for k in 0..<3 { for i in 0...4 { let q = Double(i) / 4; part.be(pt(p.x, p.y + 36 * q * (1 - q)), at: glad + (Double(k) + q) * 0.32) } }
        let off = glad + 1.1, home = hopHome(x, off, speed: 60), long = home - 0.8 - off, near = door + way * 26
        send(flower, CGSize(width: 22, height: 22), at: there + 0.6, for: off - there - 0.6, way: [hand], fade: [1, 1])
        send(flower, CGSize(width: 22, height: 22), at: off, for: long, way: (0...12).map { let q = Double($0) / 12, s = spot(x + (near - x) * q); return pt(s.x - way * 14, s.y + 18) }, fade: [1, 1])
        return play(home + 0.2)
    }

    // MARK: You

    /// Where the one that's out is right now.
    private var seen: CGPoint? {
        guard let p = mob.presentation(), p.opacity > 0.6, mob.animation(forKey: "ways") != nil else { return nil }
        return p.position
    }
    private func onMob(_ p: CGPoint) -> Bool { seen.map { abs($0.x - p.x) < 16 && p.y > $0.y && p.y < $0.y + 44 } ?? false }
    private func onPortal(_ p: CGPoint) -> Bool {
        guard isMoving, open, let portal else { return false }
        let middle = pt(portal.frame.minX + swirl.frame.midX, portal.frame.minY + swirl.frame.midY)
        return abs(p.x - middle.x) < 36 && abs(p.y - middle.y) < 34
    }
    private func onDispenser(_ p: CGPoint) -> Bool { dispenser.map { !$0.isHidden && $0.touches(p) } ?? false }

    override func touches(_ p: CGPoint) -> Bool { onMob(p) || onPortal(p) || onDispenser(p) }

    /// The one that's out goes to pieces, the dispenser shoots, and the portal sends the next.
    override func press(at p: CGPoint) -> Bool {
        guard let home, touches(p) else { return false }
        let at = seen, hit = onMob(p), fire = onDispenser(p)
        home.toss(from: p, count: 6, power: 0.6)
        guard isMoving else { return true }
        if !hit, !fire { if at == nil { go() }; return true }
        halt()
        var long = 0.1
        still {
            if let at {
                let t = hit ? 0.02 : 0.05 + max(0.1, abs(end - at.x) / 430)
                part.be(at, at: 0); part.face(right: way > 0, at: 0); show(.hit, hit ? 0 : t)
                if !hit { shootArrow(landing: t, at: pt(at.x + way * 9, at.y + 20)) }
                pop(at.x, t + 0.08, at: at.y); long = play(t + 2.3)
            } else {
                let x = end - way * 150, near = pt(x, spot(x).y + 9)
                shootArrow(landing: 0.4, at: near)
                send(arrow, CGSize(width: 30, height: 15), at: 0.4, for: 2, way: [near], fade: [1, 1, 1, 0], turn: way > 0 ? 0.35 : .pi - 0.35)
                long = 2.5
            }
        }
        resume(after: long)
        return true
    }

    // MARK: Pictures

    private func small(_ side: Double, lit: Bool = true, _ body: @escaping (Brush, ArtStyle) -> Void) -> CGImage? {
        guard let home else { return nil }
        let picture = PixelArt.draw(width: side, height: side, origin: side / 2, style: home.style, scale: max(2, home.pixelsPerPoint), colors: PixelArt.games) { body($0, home.style) }
        return lit ? home.lit(picture) : picture
    }
    private lazy var spark: CGImage? = small(8, lit: false) { b, _ in b.fill(BlocksPainter.rect(-2, -2, 4, 4), .hex(0xD9F27A)) }
    private lazy var gem = small(16, lit: false) { BlocksPainter.gem($0, 0, 0, 11, $1) }
    private lazy var puff = small(20) { b, _ in for (x, y, s) in [(-7.0, -3.0, 9.0), (-2, -8, 10), (1, -1, 7)] { b.fill(BlocksPainter.rect(x, y, s, s), .hex(0xEFE6D2)) } }
    private lazy var flower = small(28) { b, s in
        b.fill(BlocksPainter.rect(-1, 0, 2, 12), BlocksPainter.turf.main)
        for (x, y) in [(-9.0, -5.0), (4, -5), (-2.5, -11), (-2.5, 1)] { BlocksPainter.tile(b, x, y, 5.4, 5.4, BlocksPainter.copper, s, rough: 0.3) }
        BlocksPainter.tile(b, -3, -5, 6, 6, BlocksPainter.brass, s, rough: 0)
    }
    private lazy var arrow: CGImage? = {
        guard let home else { return nil }
        return home.lit(PixelArt.draw(width: 28, height: 14, origin: 0, style: home.style, scale: max(2, home.pixelsPerPoint), colors: PixelArt.games) { b in b.ctx.translateBy(x: 14, y: 7); BlocksPainter.arrow(b, home.style) })
    }()
    private lazy var cubes: [Monster: [CGImage]] = {
        var all: [Monster: [CGImage]] = [:]
        for m in Monster.allCases {
            let c = BlocksPainter.shades(m)
            all[m] = [c.light, c.main, c.dark].compactMap { k in small(10) { b, s in BlocksPainter.tile(b, -4, -4, 8, 8, (c.light, k, c.dark), s, rough: 0.4) } }
        }
        return all
    }()

    override func caught() -> [(CGImage?, CGRect)] {
        guard open else { return [] }
        let x = door + (end - door) * 0.42, p = spot(x), size = BlocksPainter.monsterSize, flip = way > 0
        var list: [(CGImage?, CGRect)] = [(looks[.grumble]?[.right].flatMap { flip ? $0.mirrored : $0 }, CGRect(x: p.x - size.width / 2, y: p.y, width: size.width, height: size.height))]
        if dispenser != nil { list.append((flip ? arrow : arrow?.mirrored, CGRect(x: x + way * 110 - 15, y: p.y + 24, width: 30, height: 15))) }
        return list
    }

    // For testing.
    override func perform(_ scene: String) -> Double? {
        guard open else { return nil }
        halt()
        var long: Double?
        still {
            switch scene {
            case "gulper": kind = .gulper; long = shot()
            case "stilts": kind = .stilts; long = shot()
            case "seenOff": kind = .stilts; long = seenOff()
            case "gift": kind = .gulper; long = gift()
            case "wander": kind = .grumble; long = wander()
            default: kind = .grumble; long = shot()
            }
        }
        return long
    }
}

private extension CGImage {
    var mirrored: CGImage? {
        guard let b = Brush(width: Double(width), height: Double(height), scale: 1) else { return nil }
        b.ctx.translateBy(x: Double(width), y: 0); b.ctx.scaleBy(x: -1, y: 1)
        b.draw(self, x: 0, y: 0, width: Double(width), height: Double(height))
        return b.image
    }
}
