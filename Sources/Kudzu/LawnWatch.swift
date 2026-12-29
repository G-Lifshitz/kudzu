import AppKit

/// Now and then somebody climbs out from under the lawn and shuffles towards the house.
/// The plants see to it, or the mower does. Whoever falls apart makes good compost.
final class LawnWatch: GameStage {
    typealias Neighbour = ZombiePainter.Neighbour

    /// One of them, on its way.
    final class Walker {
        /// `layer` cuts off what's still under the ground, `body` is the picture in it.
        let layer = CALayer(), body = CALayer()
        var who = Neighbour.sleeper, part = GamePart(), depth: [(at: Double, down: Double)] = []
        var isOut: Bool { layer.animation(forKey: "ways") != nil && (layer.presentation()?.opacity ?? 0) > 0.6 }
        var place: CGPoint { layer.presentation()?.position ?? layer.position }
    }

    static let seedSpeed = 330.0, pace = 24.0
    let walkers = (0..<3).map { _ in Walker() }
    /// From the house outwards.
    private(set) var shooters: [CALayer] = []
    private(set) var graves: [CALayer] = []
    private(set) var mower: CALayer?
    private var looks: [Neighbour: [ZombiePainter.Pose: CGImage]] = [:], ready: CGImage?, kicked: CGImage?
    /// Where the house's end of the lawn is, how long it is, and which way it goes from there.
    private var near = 0.0, long = 0.0, way = 1.0, open = false
    private var clocks: [DispatchWorkItem] = []

    override init(_ home: Backdrop) {
        super.init(home)
        let scale = home.pixelsPerPoint, style = home.style, size = ZombiePainter.size
        func draw(_ w: Double, _ h: Double, _ body: @escaping (Brush) -> Void) -> CGImage? {
            PixelArt.draw(width: w, height: h, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in b.ctx.translateBy(x: w / 2, y: h - 5); body(b) }
        }
        for who in Neighbour.allCases { for p in ZombiePainter.Pose.allCases { looks[who, default: [:]][p] = visible(ZombiePainter.picture(who, p, style: style, scale: scale)) } }
        for i in 0..<2 { graves.append(addPiece(draw(56, 56) { LawnPainter.grave($0, 0, 0, 42, i, style) }, CGSize(width: 56, height: 56), z: 9)) }
        for (i, w) in walkers.enumerated() {
            for l in [w.layer, w.body] { l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(origin: .zero, size: size) }
            w.layer.masksToBounds = true; w.layer.opacity = 0; w.layer.zPosition = 12 + Double(i) * 0.1
            w.body.position = pt(size.width / 2, 0); w.layer.addSublayer(w.body); home.planted.addSublayer(w.layer)
        }
        if home.effects.contains(.sharpshooters) {
            ready = home.lit(draw(68, 66) { LawnPainter.trumpet($0, style) }); kicked = home.lit(draw(68, 66) { LawnPainter.trumpet($0, style, kick: 1) })
            for _ in 0..<2 { let l = addPiece(nil, CGSize(width: 68, height: 66), z: 13); l.contents = ready; shooters.append(l) }
        }
        if home.effects.contains(.mower) { mower = addPiece(draw(64, 44) { LawnPainter.mower($0, style) }, CGSize(width: 64, height: 44), z: 14) }
    }

    deinit { clocks.forEach { $0.cancel() } }

    // MARK: Where it all is

    override func arrange() {
        open = false
        defer { pieces.forEach { $0.isHidden = !open }; settle() }
        guard let home, let span = home.spans().max(by: { $0.upperBound - $0.lowerBound < $1.upperBound - $1.lowerBound }), span.upperBound - span.lowerBound >= 320 else { return }
        // They come from the side that's further from the house.
        let house = home.props.first.flatMap { $0.1.isHidden ? nil : Double($0.1.position.x) } ?? span.lowerBound
        way = abs(house - span.lowerBound) <= abs(house - span.upperBound) ? 1 : -1
        near = way > 0 ? span.lowerBound : span.upperBound
        // The cottage itself isn't an obstacle, but it would look odd to park on its doorstep.
        near += way * max(0, min(140, (house - near) * way + 120))
        let room = ((way > 0 ? span.upperBound : span.lowerBound) - near) * way
        guard room >= 300 else { return }
        open = true; long = min(room, 640)
        mower?.position = spot(clear(near + way * 26), down: 12); mower?.transform = CATransform3DMakeScale(way, 1, 1)
        for (i, s) in shooters.enumerated() { s.position = spot(clear(near + way * (82 + Double(i) * 52)), down: i == 0 ? 6 : 13); s.transform = CATransform3DMakeScale(way, 1, 1) }
        for (i, g) in graves.enumerated() { g.position = spot(clear(near + way * (long - 26 - Double(i) * 74)), down: i == 0 ? 3 : 7) }
    }

    /// Beside whoever sleeps there, not on top.
    private func clear(_ x: Double) -> Double {
        guard let s = home?.sleeper.map({ Double($0.position.x) }), abs(x - s) < 46 else { return x }
        return s + (x >= s ? 46 : -46)
    }

    override func settle() {
        clocks.forEach { $0.cancel() }; clocks = []
        for l in pieces { l.removeAllAnimations() }
        for w in walkers { w.layer.removeAllAnimations(); w.body.removeAllAnimations(); w.part = GamePart(); w.depth = []; w.layer.opacity = 0 }
    }

    // MARK: Writing a scene

    private func x(_ q: Double) -> Double { near + way * long * q }
    private func show(_ w: Walker, _ p: ZombiePainter.Pose, _ t: Double) { w.part.show(looks[w.who]?[p], at: t) }

    /// Out of the ground at `x`, soil and all. Returns when it can go on.
    private func rise(_ w: Walker, _ x: Double, _ t: Double) -> Double {
        let p = spot(x, down: 9)
        w.part.face(right: way < 0, at: 0); show(w, .hit, 0); w.part.be(p, at: 0)
        w.part.fade(to: 0, at: max(0, t - 0.01)); w.part.fade(to: 1, at: t)
        w.depth = [(t, -60), (t + 0.5, -38), (t + 1.1, -34), (t + 1.8, 0)]
        for k in 0..<2 { dig(p, t + 0.1 + Double(k) * 1.1) }
        send(hill, CGSize(width: 46, height: 20), at: max(0, t - 0.2), for: 3.4, way: [pt(p.x, p.y + 10)], fade: [0, 1, 1, 1, 1, 0], z: 1)
        show(w, .left, t + 1.9)
        return t + 2.1
    }

    /// Back where it came from.
    private func sink(_ w: Walker, _ x: Double, _ t: Double, quick: Bool = false) -> Double {
        let p = spot(x, down: 9), secs = quick ? 0.7 : 1.5
        w.part.be(p, at: t); w.depth += [(t, 0), (t + secs, -60)]
        dig(p, t + 0.1)
        w.part.fade(to: 1, at: t + secs - 0.02); w.part.fade(to: 0, at: t + secs)
        send(hill, CGSize(width: 46, height: 20), at: t, for: secs + 1, way: [pt(p.x, p.y + 10)], fade: [0, 1, 1, 0], z: 1)
        return t + secs + 1
    }

    private func dig(_ p: CGPoint, _ t: Double) {
        for _ in 0..<5 {
            let dx = Double.random(in: -34...34), up = Double.random(in: 14...34)
            send(clod, CGSize(width: 7, height: 7), at: t + .random(in: 0...0.3), for: 0.7, way: (0...6).map { let q = Double($0) / 6; return pt(p.x + dx * q, p.y + 8 + up * 4 * q * (1 - q)) }, fade: [1, 1, 0], spin: 3)
        }
    }

    /// One foot, a pause, then the other one dragged after it.
    private func shuffle(_ w: Walker, _ from: Double, _ to: Double, _ t: Double, speed: Double = LawnWatch.pace) -> Double {
        let far = abs(to - from), n = max(1, Int((far / 11).rounded())), step = far / Double(n) / speed
        w.part.face(right: to > from, at: t)
        for i in 0..<n {
            let a = from + (to - from) * Double(i) / Double(n), b = from + (to - from) * Double(i + 1) / Double(n), s = t + step * Double(i)
            show(w, i % 2 == 0 ? .left : .right, s)
            let p = spot(a, down: 9), q = spot(b, down: 9)
            w.part.be(p, at: s); w.part.be(p, at: s + step * 0.3); w.part.be(pt((p.x + q.x) / 2, (p.y + q.y) / 2 + 1.6), at: s + step * 0.65)
        }
        let done = t + step * Double(n)
        w.part.be(spot(to, down: 9), at: done); show(w, .left, done)
        return done
    }

    /// From that plant, so that it lands on somebody at `x` at `t`.
    private func shoot(_ i: Int, landing t: Double, at x: Double) {
        guard shooters.indices.contains(i) else { return }
        let s = shooters[i], from = pt(s.position.x + way * LawnPainter.bell.x, s.position.y + 5 + LawnPainter.bell.y), feet = spot(x, down: 9), goal = pt(x - way * 6, feet.y + 32)
        let fly = max(0.12, abs(goal.x - from.x) / Self.seedSpeed), rise = abs(goal.x - from.x) * 0.06, start = max(0, t - fly)
        send(seed, CGSize(width: 13, height: 13), at: start, for: fly, way: (0...8).map { let q = Double($0) / 8; return pt(from.x + (goal.x - from.x) * q, from.y + (goal.y - from.y) * q + rise * 4 * q * (1 - q)) }, spin: -way * 9, z: 3)
        send(puff, CGSize(width: 14, height: 14), at: start, for: 0.45, way: [from, pt(from.x + way * 12, from.y + 5)], fade: [0.8, 0.5, 0], grow: [0.5, 1.2])
        for _ in 0..<3 { send(clod, CGSize(width: 5, height: 5), at: t, for: 0.5, way: [goal, pt(goal.x - way * .random(in: 6...20), goal.y + .random(in: 2...16)), pt(goal.x - way * .random(in: 14...30), goal.y - 24)], fade: [1, 1, 0]) }
        recoils[i, default: []].append(start)
    }
    private var recoils: [Int: [Double]] = [:]

    /// Falls apart, and something grows there.
    private func fall(_ w: Walker, _ x: Double, _ t: Double, at height: Double? = nil) {
        let p = spot(x, down: 9), y = height ?? p.y
        w.part.fade(to: 1, at: max(0, t - 0.01)); w.part.fade(to: 0, at: t)
        let bits = pieces(of: w.who)
        for i in 0..<9 {
            let dx = Double.random(in: -44...44), up = Double.random(in: 20...66), side = Double.random(in: 7...12)
            send(bits[i % bits.count], CGSize(width: side, height: side), at: t, for: .random(in: 0.7...1), way: (0...8).map { let q = Double($0) / 8; return pt(p.x + dx * q, y + 26 + up * 4 * q * (1 - q) - 22 * q) }, fade: [1, 1, 1, 0], spin: .random(in: -7...7))
        }
        for i in 0..<2 { send(puff, CGSize(width: 32, height: 32), at: t, for: 0.6, way: [pt(p.x + Double(i * 14 - 7), y + 20), pt(p.x + Double(i * 22 - 11), y + 32)], fade: [0.7, 0.5, 0], grow: [0.4, 1.1]) }
        // The hat comes down last.
        send(hat(of: w.who), CGSize(width: 30, height: 30), at: t, for: 1.5, way: (0...12).map { let q = Double($0) / 12; return pt(p.x + sin(q * 9) * 9, y + 46 + 40 * q * (1 - q) * 2 - 40 * q) }, fade: [1, 1, 1, 1, 0], z: 2)
        send(hill, CGSize(width: 40, height: 17), at: t + 0.3, for: 3.6, way: [pt(p.x, p.y + 9)], fade: [0, 1, 1, 1, 1, 0])
        let bloom = blooms[Int.random(in: 0..<blooms.count)]
        send(bloom, CGSize(width: 30, height: 44), at: t + 0.7, for: 3.2, way: [pt(p.x, p.y + 13), pt(p.x, p.y + 31), pt(p.x, p.y + 28), pt(p.x, p.y + 28), pt(p.x, p.y + 28), pt(p.x, p.y + 28)], fade: [0, 1, 1, 1, 1, 0], grow: [0.1, 1.1, 1, 1, 1, 1], z: 1)
        clock(t + 0.4) { me in me.home?.residents?.drop(from: pt(p.x + me.way * 14, p.y + 40)) }
    }

    private func clock(_ seconds: Double, _ body: @escaping (LawnWatch) -> Void) {
        let work = DispatchWorkItem { [weak self] in if let self, self.isMoving { body(self) } }
        clocks.append(work)
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    private func play(_ long: Double) -> Double {
        for w in walkers where !w.part.ways.isEmpty {
            w.part.play(on: w.layer, body: w.body, long: long)
            guard let first = w.depth.first else { continue }
            let a = CAKeyframeAnimation(keyPath: "position.y"), keys = [(at: 0.0, down: first.down)] + w.depth + [(at: long, down: w.depth.last!.down)]
            a.values = keys.map(\.down); a.keyTimes = keys.map { NSNumber(value: min(1, $0.at / long)) }; a.duration = long
            w.body.add(a, forKey: "depth")
        }
        for (i, times) in recoils {
            let a = CAKeyframeAnimation(keyPath: "contents")
            var keys: [(Double, CGImage?)] = [(0, ready)]
            for t in times.sorted() where t + 0.18 < long { keys.append((t, kicked)); keys.append((t + 0.18, ready)) }
            a.values = keys.compactMap(\.1); a.keyTimes = keys.map { NSNumber(value: $0.0 / long) } + [1]; a.calculationMode = .discrete; a.duration = long
            shooters[i].add(a, forKey: "kick")
        }
        recoils = [:]
        return long
    }

    // MARK: Scenes

    override func pause() -> Double { home?.isNight == true ? .random(in: 4...10) : .random(in: 7...18) }

    override func act() -> Double? {
        guard open else { return nil }
        recoils = [:]
        for w in walkers { w.who = Neighbour.allCases.randomElement()! }
        let luck = Double.random(in: 0..<1)
        if mower != nil, luck < 0.22 { return mow() }
        if !shooters.isEmpty, luck < 0.82 { return siege(home?.isNight == true ? .random(in: 2...3) : .random(in: 1...2)) }
        return luck < 0.92 ? smell() : trip()
    }

    /// Gets as far as the seeds let it.
    private func siege(_ n: Int) -> Double {
        var end = 0.0
        for (i, w) in walkers.prefix(n).enumerated() {
            // They keep to their own stretch, so nobody walks through anybody.
            let from = x(0.93 - Double(i) * 0.12)
            var t = rise(w, from, 0.1 + Double(i) * 1.7), at = from
            let far = min(170, long * 0.3), hits = 3, shooter = i % shooters.count
            for k in 0..<hits {
                let to = at - way * far * [0.5, 0.3, 0.2][k]
                t = shuffle(w, at, to, t); at = to
                shoot(shooter, landing: t, at: at); show(w, .hit, t)
                guard k < hits - 1 else { fall(w, at, t + 0.12); break }
                let back = at + way * 7
                w.part.be(spot(back, down: 9), at: t + 0.16); at = back; t += 0.55; show(w, .left, t); w.part.be(spot(at, down: 9), at: t)
            }
            end = max(end, t + 4.1)
        }
        return play(end)
    }

    /// Nobody stops them this time, but it's Sunday and the grass is long.
    private func mow() -> Double {
        guard let mower else { return smell() }
        var ready = 0.0, stops: [(Walker, Double)] = []
        for (i, w) in walkers.prefix(home?.isNight == true ? 3 : 2).enumerated() {
            let from = x(0.86 - Double(i) * 0.13), to = x(0.56 - Double(i) * 0.13)
            ready = max(ready, shuffle(w, from, to, rise(w, from, 0.1 + Double(i) * 0.5))); stops.append((w, to))
        }
        let start = Double(mower.position.x), far = x(0.9), speed = 230.0, out = abs(far - start) / speed, set = ready + 0.3
        for (w, at) in stops { let t = set + abs(at - way * 20 - start) / speed; show(w, .hit, t - 0.35); w.part.be(spot(at, down: 9), at: t); fall(w, at, t) }
        let turn = set + out + 0.4, back = abs(far - start) / 150, end = turn + back
        let total = max(end + 0.6, set + out + 4)
        var keys: [(Double, CGPoint)] = [(0, mower.position), (set, mower.position)]
        for k in 1...14 { let q = Double(k) / 14, at = start + (far - start) * q; keys.append((set + out * q, spot(at, down: 12))) }
        for k in 0...14 { let q = Double(k) / 14; keys.append((turn + back * q, k == 14 ? mower.position : spot(far + (start - far) * q, down: 12))) }
        keys.append((total, mower.position))
        let a = CAKeyframeAnimation(keyPath: "position"); a.values = keys.map { NSValue(point: $0.1) }; a.keyTimes = keys.map { NSNumber(value: $0.0 / total) }; a.duration = total
        let face = CAKeyframeAnimation(keyPath: "transform"), there = CATransform3DMakeScale(way, 1, 1), home = CATransform3DMakeScale(-way, 1, 1)
        face.values = [there, home, there].map { NSValue(caTransform3D: $0) }; face.keyTimes = [0, NSNumber(value: (turn - 0.1) / total), NSNumber(value: end / total), 1]; face.calculationMode = .discrete; face.duration = total
        mower.add(a, forKey: "drive"); mower.add(face, forKey: "face")
        for k in 0..<Int(out / 0.12) {   // clippings
            let q = Double(k) * 0.12 / out, p = spot(start + (far - start) * q)
            send(blade, CGSize(width: 9, height: 9), at: set + out * q, for: 0.7, way: [pt(p.x - way * 14, p.y + 8), pt(p.x - way * 26, p.y + .random(in: 18...34)), pt(p.x - way * 38, p.y + 6)], fade: [1, 1, 0], spin: 5)
        }
        return play(total)
    }

    /// Only wanted to smell the flowers.
    private func smell() -> Double {
        let w = walkers[0], from = x(0.88), to = x(0.6), t = shuffle(w, from, to, rise(w, from, 0.1)), p = spot(to, down: 9)
        let flower = pt(p.x - way * 21, p.y + 25), image = blooms[Int.random(in: 0..<blooms.count)]
        send(image, CGSize(width: 30, height: 44), at: 0.2, for: t + 1.4, way: [flower], fade: [0, 1, 1, 1, 1, 1, 1, 1], z: -1)
        show(w, .sniff, t + 0.5); w.part.be(p, at: t + 0.5)
        for k in 0..<3 { send(heart, CGSize(width: 10, height: 10), at: t + 0.7 + Double(k) * 0.45, for: 1.1, way: [pt(p.x + Double(k * 5 - 5), p.y + 60), pt(p.x + Double(k * 9 - 9), p.y + 84)], fade: [0, 1, 0], grow: [0.5, 1]) }
        // Takes it along.
        let off = t + 2.3, back = to + way * 74, there = shuffle(w, to, back, off, speed: 34), carried = there - off
        send(image, CGSize(width: 30, height: 44), at: t + 1.6, for: off - t - 1.6, way: [flower, pt(flower.x + way * 3, flower.y + 10)], z: 4)
        send(image, CGSize(width: 30, height: 44), at: off, for: carried, way: (0...10).map { let s = spot(to + (back - to) * Double($0) / 10, down: 9); return pt(s.x + way * 17, s.y + 34) }, z: 4)
        send(image, CGSize(width: 30, height: 44), at: there, for: 1.4, way: [pt(spot(back).x + way * 17, spot(back, down: 9).y + 34), pt(spot(back).x + way * 17, spot(back, down: 9).y - 12)], fade: [1, 1, 0], z: 4)
        return play(sink(w, back, there))
    }

    /// Doesn't look where it's going, and the mole has been at work.
    private func trip() -> Double {
        let w = walkers[0], from = x(0.9), hole = x(0.66), t = shuffle(w, from, hole, rise(w, from, 0.1)), p = spot(hole, down: 9)
        send(hill, CGSize(width: 40, height: 17), at: 0.2, for: t, way: [pt(p.x - way * 6, p.y + 9)], fade: [0, 1, 1, 1, 1, 1], z: -1)
        show(w, .hit, t + 0.1); w.depth += [(t + 0.1, 0), (t + 0.3, -26), (t + 1.6, -26), (t + 1.9, -60)]
        w.part.be(p, at: t + 0.1); dig(p, t + 0.15); dig(p, t + 1.6)
        w.part.fade(to: 1, at: t + 1.88); w.part.fade(to: 0, at: t + 1.9)
        send(hat(of: w.who), CGSize(width: 30, height: 30), at: t + 1.7, for: 1.8, way: [pt(p.x, p.y + 30), pt(p.x + 5, p.y + 48), pt(p.x - 4, p.y + 20), pt(p.x, p.y + 8), pt(p.x, p.y + 8)], fade: [1, 1, 1, 1, 0], z: 2)
        return play(t + 3.6)
    }

    // MARK: You

    private func walker(at p: CGPoint) -> Walker? { walkers.first { $0.isOut && abs($0.place.x - p.x) < 17 && p.y > $0.place.y && p.y < $0.place.y + 58 } }
    private func piece(at p: CGPoint, _ list: [CALayer]) -> Int? { list.firstIndex { !$0.isHidden && ($0.presentation() ?? $0).frame.insetBy(dx: 10, dy: 4).contains(p) } }

    override func touches(_ p: CGPoint) -> Bool { open && (walker(at: p) != nil || piece(at: p, pieces) != nil) }

    /// Click one of them and it falls apart. Click a plant and it shoots, the mower and it mows, a grave and somebody answers.
    override func press(at p: CGPoint) -> Bool {
        guard let home, open, touches(p) else { return false }
        let hit = walker(at: p), out = walkers.filter(\.isOut).map { ($0, $0.place) }, plant = piece(at: p, shooters), drives = mower.flatMap { piece(at: p, [$0]) } != nil
        home.toss(from: p, count: 6, power: 0.6)
        guard isMoving else { return true }
        if hit == nil, plant == nil {
            // A grave, or the mower: a new scene, unless one is going on.
            guard out.isEmpty else { return true }
            guard drives else { go(); return true }
            halt()
            var time = 0.1
            still { recoils = [:]; for w in walkers { w.who = Neighbour.allCases.randomElement()! }; time = mow() }
            resume(after: time)
            return true
        }
        halt()
        var time = 0.1
        still {
            recoils = [:]
            // The plant takes the nearest one. The others have seen enough.
            let target = hit ?? out.min { abs($0.1.x - p.x) < abs($1.1.x - p.x) }?.0
            for (w, at) in out {
                w.part.face(right: way < 0, at: 0); w.part.fade(to: 1, at: 0); w.part.be(at, at: 0); show(w, .hit, 0); w.depth = [(0, 0)]
                if w === target {
                    let t = hit != nil ? 0.05 : max(0.12, abs(at.x - p.x) / Self.seedSpeed)
                    if let plant { shoot(plant, landing: t, at: at.x) }
                    fall(w, at.x, t + 0.05, at: at.y); time = max(time, t + 4)
                } else { time = max(time, sink(w, at.x, 0.4, quick: true)) }
            }
            if out.isEmpty, let plant { shoot(plant, landing: 0.7, at: shooters[plant].position.x + way * 200); time = 1.6 }
            time = play(time)
        }
        resume(after: time)
        return true
    }

    // MARK: Pictures

    private func small(_ w: Double, _ h: Double, _ body: @escaping (Brush, ArtStyle) -> Void) -> CGImage? {
        guard let home else { return nil }
        return home.lit(PixelArt.draw(width: w, height: h, origin: 0, style: home.style, scale: max(2, home.pixelsPerPoint), colors: PixelArt.games) { b in b.ctx.translateBy(x: w / 2, y: h / 2); body(b, home.style) })
    }
    private lazy var seed = small(14, 14) { LawnPainter.seed($0, $1) }
    private lazy var puff = small(20, 20) { b, _ in b.circle(0, 0, 8, .hex(0xF4EAD2)) }
    private lazy var clod = small(10, 10) { b, s in b.solid(CGPath(ellipseIn: CGRect(x: -4, y: -3.4, width: 8, height: 6.8), transform: nil), LawnPainter.soil, s) }
    private lazy var blade = small(12, 12) { b, s in BackdropPainter.leafBlade(b, -5, 0, 10, 0.3, s, tone: 0) }
    private lazy var hill = small(46, 20) { b, s in LawnPainter.molehill(b, 0, 7, 42, s) }
    private lazy var heart = small(12, 12) { b, _ in b.fill(shape { p in p.move(to: pt(0, 5)); p.addCurve(to: pt(0, -2.4), control1: pt(-9, -1), control2: pt(-4, -7)); p.addCurve(to: pt(0, 5), control1: pt(4, -7), control2: pt(9, -1)) }, .hex(0x8CC84B)) }
    private lazy var blooms: [CGImage?] = (0..<3).map { c in small(30, 44) { b, s in
        b.stroke(shape { p in p.move(to: pt(0, 21)); p.addQuadCurve(to: pt(1, -10), control: pt(-4, 6)) }, LawnPainter.leaf.main, 2.4)
        for a in [-0.5, -2.7] { BackdropPainter.leafBlade(b, -1, 12, 12, a, s, tone: 1) }
        BackdropPainter.blossom(b, 1, -11, 8.6, c, s)
    } }
    private var hats: [Neighbour: CGImage] = [:], scraps: [Neighbour: [CGImage?]] = [:]
    /// Cut out of the head's own picture, so it's the same hat.
    private func hat(of who: Neighbour) -> CGImage? {
        if let h = hats[who] { return h }
        let h = small(30, 30) { b, s in
            b.ctx.clip(to: CGRect(x: -15, y: -15, width: 30, height: 18)); b.ctx.translateBy(x: 0, y: 8)
            ZombiePainter.hat(b, who, s)
        }
        hats[who] = h
        return h
    }
    private func pieces(of who: Neighbour) -> [CGImage?] {
        if let s = scraps[who] { return s }
        let c = ZombiePainter.clothes(who)
        let s: [CGImage?] = [small(12, 12) { b, s in b.solid(shape { p in p.addLines(between: [pt(-5, -3), pt(4, -4), pt(5, 2), pt(1, 1), pt(-1, 4), pt(-4, 2)]); p.closeSubpath() }, c, s) },
                             small(12, 12) { b, s in b.stroke(shape { p in p.move(to: pt(-3, 0)); p.addLine(to: pt(3, 0)) }, .hex(0xF4EAD2), 2.4); for (x, y) in [(-4.0, -1.4), (-4, 1.4), (4, -1.4), (4, 1.4)] { b.circle(x, y, 1.6, .hex(0xFFF6E6)) } },
                             clod]
        scraps[who] = s
        return s
    }

    override func caught() -> [(CGImage?, CGRect)] {
        guard open else { return [] }
        let size = ZombiePainter.size
        func one(_ who: Neighbour, _ pose: ZombiePainter.Pose, _ q: Double) -> (CGImage?, CGRect) {
            let p = spot(x(q), down: 9), i = looks[who]?[pose]
            return (way < 0 ? i?.mirrored : i, CGRect(x: p.x - size.width / 2, y: p.y, width: size.width, height: size.height))
        }
        var list = [one(.gardener, .left, 0.8), one(.postie, .right, 0.66), one(.sleeper, .hit, 0.52)]
        if !shooters.isEmpty { for q in [0.36, 0.44] { let p = spot(x(q), down: 9); list.append((seed, CGRect(x: p.x - 6, y: p.y + 36, width: 13, height: 13))) } }
        return list
    }

    // For testing.
    override func perform(_ scene: String) -> Double? {
        guard open else { return nil }
        halt()
        var time: Double?
        still {
            recoils = [:]
            for (i, w) in walkers.enumerated() { w.who = Neighbour.allCases[i] }
            switch scene {
            case "mow": time = mow()
            case "smell": time = smell()
            case "trip": time = trip()
            default: time = shooters.isEmpty ? smell() : siege(scene == "horde" ? 3 : 1)
            }
        }
        return time
    }
}
