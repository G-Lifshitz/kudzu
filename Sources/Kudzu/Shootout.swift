import AppKit

/// Two little teams who won't come out from behind their crates. They look over the top,
/// shoot, duck and change places. Now and then someone leaves a bomb.
final class Shootout: GameStage {
    typealias Team = FighterPainter.Team
    typealias Pose = FighterPainter.Pose

    final class Fighter {
        let layer = CALayer(), body = CALayer(), team: Team
        fileprivate(set) var x = 0.0
        /// Knocked out, and not back yet.
        fileprivate(set) var out = false
        fileprivate var part = GamePart()
        /// The scarves are on the left, so they look right.
        var facesRight: Bool { team == .scarves }
        fileprivate init(_ team: Team) { self.team = team }
    }

    private(set) var fighters: [Fighter] = []
    /// From left to right; the one in the middle is anybody's.
    private(set) var covers: [CALayer] = []
    private var mark: CALayer?
    private lazy var looks: [Team: [Pose: CGImage]] = {
        var all: [Team: [Pose: CGImage]] = [:]
        guard let home else { return all }
        for t in Team.allCases { for p in Pose.allCases { all[t, default: [:]][p] = home.lit(FighterPainter.picture(t, p, style: home.style, scale: home.pixelsPerPoint)) } }
        return all
    }()
    private var arena: ClosedRange<Double>?
    /// Between two shots, so nothing ever flickers.
    static let beat = 0.72
    /// How often the lamp may change in a second.
    static let fastestBlink = 3.0

    // The bomb
    enum Bomb { case none, armed, safe }
    private(set) var bomb = Bomb.none
    private(set) var bombLayer: CALayer?
    private var bombAt = Date().addingTimeInterval(.random(in: 90...240)), bombClock: DispatchWorkItem?
    static func untilNextBomb() -> Double { .random(in: 240...540) }

    override init(_ home: Backdrop) {
        super.init(home)
        let scale = home.pixelsPerPoint, style = home.style
        if home.effects.contains(.bomb) {
            let picture = PixelArt.draw(width: 72, height: 24, origin: 0, style: style, scale: scale, colors: PixelArt.games) { b in b.ctx.translateBy(x: 36, y: 17); FighterPainter.mark(b, style) }
            mark = addPiece(picture, CGSize(width: 72, height: 24), z: 1)
        }
        for t in [Team.scarves, .scarves, .helmets, .helmets] {
            let f = Fighter(t)
            for l in [f.layer, f.body] { l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(origin: .zero, size: FighterPainter.size) }
            f.body.position = pt(FighterPainter.size.width / 2, 0); f.layer.zPosition = 10
            f.layer.addSublayer(f.body); home.planted.addSublayer(f.layer); fighters.append(f)
        }
        // After the fighters: a postcard draws things in this order.
        for kind in [1, 0, 3, 2, 1] { covers.append(addPiece(FighterPainter.cover(kind, style: style, scale: scale), FighterPainter.coverSize, z: 11)) }
    }

    deinit { bombClock?.cancel() }

    // MARK: Where they are

    override func arrange() {
        let span = home?.spans().max { $0.upperBound - $0.lowerBound < $1.upperBound - $1.lowerBound }
        guard let span, span.upperBound - span.lowerBound >= 300 else {
            arena = nil
            pieces.forEach { $0.isHidden = true }; fighters.forEach { $0.layer.isHidden = true }
            return
        }
        let wide = min(span.upperBound - span.lowerBound, 760), mid = (span.lowerBound + span.upperBound) / 2, room = mid - wide / 2...mid + wide / 2
        arena = room
        // Two behind each other on both sides if there's room, and one in the middle.
        let big = wide >= 560, l = room.lowerBound, r = room.upperBound
        let xs: [Double?] = big ? [l + 38, l + 160, mid, r - 160, r - 38] : [l + 38, nil, nil, nil, r - 38]
        for (c, x) in zip(covers, xs) { c.isHidden = x == nil; if let x { c.position = spot(x, down: 12) } }
        mark?.isHidden = false; mark?.position = spot(bombX, down: 19)
        for (i, f) in fighters.enumerated() {
            let own = xs[[0, 1, 3, 4][i]]
            f.layer.isHidden = own == nil; f.x = own ?? f.x
        }
        settle()
    }

    private var bombX: Double {
        guard let arena else { return 0 }
        let mid = (arena.lowerBound + arena.upperBound) / 2
        return covers[2].isHidden ? mid : mid + 62
    }

    override func settle() {
        bombClock?.cancel(); bombClock = nil; bombLayer?.removeFromSuperlayer(); bombLayer = nil; bomb = .none
        for (i, f) in fighters.enumerated() {
            [f.layer, f.body].forEach { $0.removeAllAnimations() }
            f.part = GamePart()
            f.layer.position = spot(f.x); f.layer.opacity = f.out ? 0 : 1
            f.body.transform = CATransform3DMakeScale(f.facesRight ? -1 : 1, 1, 1)
            // One on each side keeps a lookout, so there's something to see when nothing moves.
            f.body.contents = looks[f.team]?[!isMoving && (i == 1 || i == 3) ? .aim : .duck]
        }
    }

    private var present: [Fighter] { fighters.filter { !$0.layer.isHidden } }
    private func up(_ t: Team) -> [Fighter] { present.filter { $0.team == t && !$0.out } }

    // MARK: Writing a scene

    private func show(_ f: Fighter, _ pose: Pose, _ t: Double) { f.part.show(looks[f.team]?[pose], at: t) }

    /// Runs there and says when it arrives.
    private func run(_ f: Fighter, from: Double? = nil, to x: Double, at t: Double, speed: Double = 150) -> Double {
        let start = from ?? f.x, long = abs(x - start), seconds = max(0.1, long / speed), n = max(2, Int(seconds / 0.13))
        f.part.face(right: x > start, at: t)
        for i in 0...n {
            let q = Double(i) / Double(n), p = spot(start + (x - start) * q)
            f.part.be(pt(p.x, p.y + (i % 2 == 1 ? 3 : 0)), at: t + seconds * q)
            if i < n { show(f, i % 2 == 0 ? .run : .step, t + seconds * q) }
        }
        f.part.face(right: f.facesRight, at: t + seconds)
        f.x = x
        return t + seconds
    }

    /// One shot from where `f` stands, over there. Returns when it lands.
    private func shoot(_ f: Fighter, at t: Double, to goal: CGPoint, dust: Bool = true) -> Double {
        guard let home else { return t }
        let side: Double = f.facesRight ? 1 : -1, feet = spot(f.x), from = pt(feet.x + side * -FighterPainter.muzzle.x, feet.y + 5 + FighterPainter.muzzle.y)
        let far = hypot(goal.x - from.x, goal.y - from.y), fly = max(0.12, far / 1100), angle = atan2(goal.y - from.y, goal.x - from.x)
        show(f, .shoot, t); show(f, .aim, t + 0.14)
        send(flash, CGSize(width: 24, height: 24), at: t, for: 0.2, way: [pt(from.x + side * 5, from.y)], fade: [0.9, 0.7, 0], grow: [0.7, 1, 0.8])
        send(tracer, CGSize(width: 26, height: 4), at: t + 0.02, for: fly, way: [from, goal], fade: [1, 1, 0.8], turn: angle)
        send(casing, CGSize(width: 7, height: 7), at: t, for: 0.6, way: (0...6).map { let q = Double($0) / 6; return pt(from.x - side * (14 + 16 * q), from.y + 46 * q * (1 - q) - 24 * q * q) }, fade: [1, 1, 0], spin: 7)
        guard dust else { return t + fly }
        for i in 0..<3 {
            let dx = Double.random(in: 5...17) * -side, up = Double.random(in: 4...15)
            send(puff, CGSize(width: 13, height: 13), at: t + fly + Double(i) * 0.03, for: 0.55, way: [goal, pt(goal.x + dx, goal.y + up)], fade: [0.8, 0.5, 0], grow: [0.4, 1.3])
        }
        for (image, size) in home.crumbs.prefix(2) {
            let dx = Double.random(in: 8...22) * -side
            send(image, CGSize(width: size, height: size), at: t + fly, for: 0.5, way: (0...5).map { let q = Double($0) / 5; return pt(goal.x + dx * q, goal.y + 60 * q * (1 - q) - 12 * q * q) }, fade: [1, 1, 0])
        }
        return t + fly
    }

    /// Down in a heap, and gone in a puff.
    private func knockOut(_ f: Fighter, at t: Double) {
        let p = spot(f.x), back: Double = f.facesRight ? -1 : 1
        show(f, .hit, t)
        f.part.be(p, at: t)
        for i in 1...6 { let q = Double(i) / 6; f.part.be(pt(p.x + back * 24 * q, p.y + 88 * q * (1 - q)), at: t + 0.5 * q) }
        f.part.fade(to: 1, at: t + 0.46); f.part.fade(to: 0, at: t + 0.54)
        let end = pt(p.x + back * 24, p.y + 15)
        send(poof, CGSize(width: 44, height: 44), at: t + 0.46, for: 0.7, way: [end, pt(end.x, end.y + 12)], fade: [1, 0.9, 0], grow: [0.4, 1, 1.25])
        for i in 0..<4 {   // seeing stars
            let a = 0.5 + Double(i) * 0.7
            send(star, CGSize(width: 9, height: 9), at: t + 0.46, for: 0.8, way: [end, pt(end.x + cos(a) * 34, end.y + 6 + sin(a) * 30)], fade: [1, 1, 0], spin: 3)
        }
        f.out = true
    }

    /// Attaches every part. Everyone already looks the way they will when it's over.
    private func play(_ long: Double) -> Double {
        for f in fighters where !f.layer.isHidden {
            f.layer.position = spot(f.x); f.layer.opacity = f.out ? 0 : 1
            f.body.contents = looks[f.team]?[.duck]
            if f.part.end > 0 { f.part.play(on: f.layer, body: f.body, long: long) }
        }
        return long
    }

    // MARK: Scenes

    override func pause() -> Double { .random(in: 2.2...6.5) }

    override func act() -> Double? {
        guard arena != nil else { return nil }
        if home?.effects.contains(.bomb) == true, Date() >= bombAt, let carrier = up(.scarves).first, !up(.helmets).isEmpty { return plant(carrier) }
        // Whoever was knocked out comes back in from the side.
        if let f = present.first(where: \.out), Bool.random() || up(f.team).isEmpty { return comeBack(f) }
        guard let a = up(Bool.random() ? .scarves : .helmets).randomElement(), let b = up(a.team == .scarves ? .helmets : .scarves).randomElement() else {
            return present.first(where: \.out).flatMap(comeBack)
        }
        switch Double.random(in: 0..<1) {
        case ..<0.62: return exchange(a, b)
        case ..<0.84 where !covers[2].isHidden: return dash(a, b)
        default: return lookOut(a, b)
        }
    }

    /// Where a shot at someone goes: at them, or at what they're hiding behind.
    private func goal(_ f: Fighter, hits: Bool) -> CGPoint {
        let p = spot(f.x), side: Double = f.facesRight ? 1 : -1
        return hits ? pt(p.x, p.y + 27) : pt(p.x + side * .random(in: 18...25), p.y + .random(in: 9...24))
    }

    private func exchange(_ a: Fighter, _ b: Fighter) -> Double {
        let shots = Int.random(in: 1...2), hit = Double.random(in: 0..<1) < 0.4
        var t = 0.1
        show(a, .duck, 0); show(b, .duck, 0)
        show(a, .aim, t); t += 0.55
        for _ in 0..<shots { _ = shoot(a, at: t, to: goal(b, hits: false)); t += Self.beat }
        // Now the other one has had enough.
        show(b, .aim, t); t += 0.5
        if !hit { show(a, .duck, t - 0.12) }
        var last = shoot(b, at: t, to: goal(a, hits: hit), dust: !hit); t += Self.beat
        if hit { knockOut(a, at: last); show(b, .cheer, last + 0.5); t = last + 1.6 } else { last = shoot(b, at: t, to: goal(a, hits: false)); t += 0.6 }
        show(b, .duck, t)
        return play(t + 0.5)
    }

    /// Makes a run for the middle, has a go from there and comes back.
    private func dash(_ a: Fighter, _ b: Fighter) -> Double {
        guard let arena else { return 0.1 }
        let home = a.x, mid = (arena.lowerBound + arena.upperBound) / 2 - (a.facesRight ? 9 : -9)
        show(b, .duck, 0); show(b, .aim, 0.25)
        let there = run(a, to: mid, at: 0.1)
        // Always a step behind.
        var t = 0.7
        while t < there - 0.2 {
            let q = (t - 0.1) / (there - 0.1), x = home + (mid - home) * q - (a.facesRight ? 26 : -26)
            _ = shoot(b, at: t, to: pt(x, spot(x).y + 8)); t += Self.beat
        }
        show(a, .duck, there); show(b, .duck, max(there, t) + 0.1)
        t = max(there, t) + 0.6
        show(a, .aim, t); t += 0.45
        for _ in 0..<2 { _ = shoot(a, at: t, to: goal(b, hits: false)); t += Self.beat }
        show(a, .duck, t); t += 0.4
        let back = run(a, from: mid, to: home, at: t)
        show(a, .duck, back)
        return play(back + 0.4)
    }

    /// Nobody shoots. Both look, and both wish they hadn't.
    private func lookOut(_ a: Fighter, _ b: Fighter) -> Double {
        show(a, .duck, 0); show(b, .duck, 0)
        show(a, .aim, 0.2); show(b, .aim, 1.1); show(a, .duck, 1.5); show(b, .duck, 1.75); show(a, .aim, 2.7); show(a, .duck, 3.3)
        return play(3.7)
    }

    private func comeBack(_ f: Fighter) -> Double? {
        guard let arena else { return nil }
        let from = f.facesRight ? arena.lowerBound - 4 : arena.upperBound + 4
        f.out = false
        send(poof, CGSize(width: 40, height: 40), at: 0, for: 0.6, way: [pt(from, spot(from).y + 20)], fade: [0.9, 0.8, 0], grow: [0.5, 1.1])
        f.part.fade(to: 0, at: 0); f.part.fade(to: 1, at: 0.2)
        let there = run(f, from: from, to: f.x, at: 0.1, speed: 130)
        show(f, .cheer, there); show(f, .duck, there + 0.7)
        return play(there + 1)
    }

    // MARK: The bomb

    /// When its lamp changes: slowly at first, and never faster than `fastestBlink`.
    static func blinks(for long: Double) -> [Double] {
        var t = 0.0, list: [Double] = []
        while t < long { list.append(t); t += max(1 / fastestBlink, 0.95 * (1 - t / long * 0.75)) }
        return list
    }

    /// Someone runs out, leaves it on the mark and runs. It's put out in time, or it isn't.
    private func plant(_ f: Fighter) -> Double? {
        guard let home else { return nil }
        bombAt = Date().addingTimeInterval(Self.hurried ? 0 : Self.untilNextBomb())
        let own = f.x, x = bombX, there = run(f, to: x - 24, at: 0.2)
        f.part.face(right: true, at: there); show(f, .kneel, there)
        let down = there + 1.3, back = run(f, from: x - 24, to: own, at: down + 0.1)
        show(f, .duck, back)
        let fuse = 9.0, saved = Bool.random(), at = spot(x, down: 14), lampAt = pt(at.x, at.y + 5 + 24)
        let picture = home.lit(PixelArt.draw(width: 44, height: 36, origin: 0, style: home.style, scale: home.pixelsPerPoint, colors: PixelArt.games) { b in b.ctx.translateBy(x: 22, y: 31); FighterPainter.bomb(b, home.style) })
        var end = down + fuse
        if saved, let hero = up(.helmets).min(by: { abs($0.x - x) < abs($1.x - x) }) {
            let from = hero.x, go = down + 2.2, near = run(hero, to: x + 24, at: go)
            show(hero, .duck, 0); hero.part.face(right: false, at: near); show(hero, .kneel, near)
            end = min(down + fuse - 0.6, near + 2.4)
            show(hero, .cheer, end)
            let home = run(hero, from: x + 24, to: from, at: end + 1.5)
            show(hero, .duck, home)
            send(FighterPainter.lamp(true, self.home?.style ?? .botanical), CGSize(width: 24, height: 24), at: end, for: 1.4, way: [lampAt], fade: [1, 1, 1, 0], z: 2)
        }
        let gone = saved ? end + 1.4 : end
        let thing = send(picture, CGSize(width: 44, height: 36), at: down - 0.5, for: gone - down + 0.5, way: [pt(at.x, at.y + 18)], fade: saved ? [0, 1, 1, 1, 1, 1, 1, 0] : [0, 1, 1, 1, 1, 1, 1, 1], z: -4)
        bombLayer = thing
        // The lamp, on and off.
        let lamp = CALayer(), times = Self.blinks(for: end - down)
        lamp.contents = FighterPainter.lamp(false, home.style); lamp.bounds = CGRect(x: 0, y: 0, width: 24, height: 24); lamp.position = lampAt; lamp.opacity = 0; lamp.zPosition = 1
        let blink = CAKeyframeAnimation(keyPath: "opacity")
        blink.values = times.enumerated().map { $0.offset % 2 == 0 ? 1.0 : 0 }; blink.keyTimes = times.map { NSNumber(value: $0 / (end - down)) } + [1]
        blink.calculationMode = .discrete; blink.duration = end - down; blink.beginTime = CACurrentMediaTime() + down
        lamp.add(blink, forKey: "blink"); air.addSublayer(lamp)
        // It can be clicked from when it's down until it's over.
        clock(down) { me in me.bomb = .armed; me.clock(end - down) { me in me.bomb = saved ? .safe : .none; if !saved { me.home?.residents?.startle() } } }
        guard !saved else { return play(max(end + 2, fighters.map(\.part.end).max() ?? 0) + 0.5) }
        explode(pt(at.x, at.y + 22), at: end)
        return play(end + 4.6)
    }

    private func clock(_ seconds: Double, _ body: @escaping (Shootout) -> Void) {
        let work = DispatchWorkItem { [weak self] in self.map(body) }
        bombClock = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    /// Swells up once, softly, and turns to smoke. Nothing else on the screen changes.
    private func explode(_ p: CGPoint, at t: Double) {
        guard let home else { return }
        let blast = home.lit(PixelArt.draw(width: 100, height: 100, origin: 50, style: home.style, scale: home.pixelsPerPoint, colors: PixelArt.games) { FighterPainter.blast($0, home.style) })
        let smoke = home.lit(PixelArt.draw(width: 44, height: 44, origin: 22, style: home.style, scale: home.pixelsPerPoint, colors: PixelArt.games) { FighterPainter.smoke($0, home.style) })
        for (dx, dy, late, size) in [(0.0, 10.0, 0.0, 104.0), (-30, 4, 0.1, 64), (31, 7, 0.16, 58)] {
            send(blast, CGSize(width: size, height: size), at: t + late, for: 1.1, way: [pt(p.x + dx * 0.4, p.y), pt(p.x + dx, p.y + dy), pt(p.x + dx, p.y + dy + 10)], fade: [0, 0.95, 0.9, 0.5, 0], grow: [0.25, 0.92, 1.05, 1.1], spin: 0.3)
        }
        for i in 0..<9 {
            let dx = Double.random(in: -46...46), up = Double.random(in: 60...150), size = Double.random(in: 34...62)
            send(smoke, CGSize(width: size, height: size), at: t + 0.35 + Double(i) * 0.09, for: .random(in: 2.4...3.2), way: (0...6).map { let q = Double($0) / 6; return pt(p.x + dx * easeOut(q) + sin(q * 5 + Double(i)) * 5, p.y + up * easeOut(q)) }, fade: [0, 0.75, 0.55, 0.3, 0], grow: [0.5, 1.1, 1.6], z: -1)
        }
        let plank = home.lit(PixelArt.draw(width: 20, height: 20, origin: 10, style: home.style, scale: home.pixelsPerPoint, colors: PixelArt.games) { $0.solid(BombsitePainter.box(-8, -2, 16, 4), BombsitePainter.wood, home.style) })
        for i in 0..<10 {
            let dx = Double.random(in: 40...130) * (i % 2 == 0 ? 1 : -1), up = Double.random(in: 110...250)
            send(plank, CGSize(width: 20, height: 20), at: t + 0.05, for: 1.3, way: (0...10).map { let q = Double($0) / 10; return pt(p.x + dx * q, p.y + up * 4 * q * (1 - q) * 0.6 - 20 * q) }, fade: [1, 1, 1, 0], spin: .random(in: -9...9))
        }
        // Whatever hides behind crates looks out when it's over.
        for f in present where !f.out { show(f, .duck, 0); show(f, .aim, t + 2.6); show(f, .duck, t + 3.9) }
    }

    // MARK: You

    private func fighter(at p: CGPoint) -> Fighter? {
        present.last { f in
            guard !f.out else { return false }
            let feet = (f.layer.presentation() ?? f.layer).position
            return abs(feet.x - p.x) < 11 && p.y > feet.y + 4 && p.y < feet.y + 42
        }
    }
    private var bombIsUnder: (CGPoint) -> Bool { { p in self.bomb == .armed && self.bombLayer.map { abs($0.position.x - p.x) < 18 && abs($0.position.y - p.y) < 20 } ?? false } }

    override func touches(_ p: CGPoint) -> Bool { bombIsUnder(p) || fighter(at: p) != nil || covers.contains { !$0.isHidden && $0.touches(p) } }

    /// The bomb is put out, a fighter takes offence, and whatever they hide behind gets shot at.
    override func press(at p: CGPoint) -> Bool {
        guard let home, touches(p) else { return false }
        if bombIsUnder(p) {
            home.say("Defused", at: pt(p.x, p.y + 50))
            if isMoving { halt(); wait() }
            return true
        }
        home.toss(from: p, count: 7, power: 0.7)
        guard isMoving, bomb == .none else { return true }
        halt()
        var long = 0.1
        still {
            if let f = fighter(at: p) { show(f, .aim, 0); knockOut(f, at: 0.05); long = play(1.5) }
            else if let x = covers.first(where: { !$0.isHidden && $0.touches(p) })?.position.x, let f = present.filter({ !$0.out }).min(by: { abs($0.x - x) < abs($1.x - x) }) {
                show(f, .aim, 0); show(f, .duck, 1.1); long = play(1.4)
            }
        }
        resume(after: long)
        return true
    }

    // MARK: Pictures

    private func small(_ side: Double, _ body: @escaping (Brush, ArtStyle) -> Void) -> CGImage? {
        guard let home else { return nil }
        return PixelArt.draw(width: side, height: side, origin: side / 2, style: home.style, scale: max(2, home.pixelsPerPoint), colors: PixelArt.games) { body($0, home.style) }
    }
    private lazy var flash = small(24) { FighterPainter.flash($0, $1) }
    private lazy var poof = home?.lit(small(40) { FighterPainter.poof($0, $1) })
    private lazy var casing = home?.lit(small(12) { BombsitePainter.casing($0, 0, 0, 9, 0, $1) })
    private lazy var puff = home?.lit(small(20) { b, _ in b.circle(0, 0, 8, .hex(0xE0BE8A)) })
    private lazy var star: CGImage? = small(12) { b, _ in
        b.fill(shape { p in for i in 0..<10 { let a = Double(i) * .pi / 5 - .pi / 2, r = i % 2 == 0 ? 5.4 : 2.4; p.begin(i == 0, pt(cos(a) * r, sin(a) * r)) }; p.closeSubpath() }, .hex(0xFFD968))
    }
    private lazy var tracer: CGImage? = {
        guard let b = Brush(width: 26, height: 4, scale: 2) else { return nil }
        b.fill(BombsitePainter.box(0, 0.6, 26, 2.8, round: home?.style == .pixel ? 0 : 1.4), [(0, .rgb(255, 190, 90, 0)), (0.6, .rgb(255, 206, 110, 0.9)), (1, .rgb(255, 246, 214))], from: .zero, to: pt(26, 0))
        return b.image
    }()

    override func caught() -> [(CGImage?, CGRect)] {
        guard arena != nil, present.count == 4 else { return [] }
        let f = fighters[1], p = spot(f.x), y = p.y + 5 + FighterPainter.muzzle.y, x = p.x - FighterPainter.muzzle.x, hit = goal(fighters[3], hits: false)
        return [(flash, CGRect(x: x - 7, y: y - 12, width: 24, height: 24)), (tracer, CGRect(x: x + 90, y: y - 1, width: 26, height: 4)), (tracer, CGRect(x: x + 210, y: y - 1, width: 26, height: 4)),
                (puff, CGRect(x: hit.x - 14, y: hit.y, width: 12, height: 12)), (puff, CGRect(x: hit.x - 7, y: hit.y + 5, width: 15, height: 15))]
    }

    // For testing.
    override func perform(_ scene: String) -> Double? {
        halt()
        fighters.forEach { $0.out = false }
        var long: Double?
        still {
            let a = up(.scarves).last, b = up(.helmets).first
            guard let a, let b else { return }
            switch scene {
            case "exchange": long = exchange(a, b)
            case "dash": long = dash(a, b)
            case "bomb": long = plant(a)
            default: long = lookOut(a, b)
            }
        }
        return long
    }
    func bombIsDue() { bombAt = .distantPast }
}
