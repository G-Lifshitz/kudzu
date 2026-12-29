import AppKit

/// What goes on by itself on the ground of a Games scenery. It's planned a scene at a
/// time: macOS plays the whole plan, and nothing runs in between but one timer.
class GameStage {
    /// How long and high something is on its way, for `send`.
    typealias Way = [CGPoint]

    weak var home: Backdrop?
    /// Whatever is in the air. Emptied after every scene.
    let air = CALayer()
    private(set) var isMoving = false
    /// Things that stand still, and that others keep clear of.
    private(set) var pieces: [CALayer] = []
    private var next: DispatchWorkItem?
    // For testing: open … --args -restless YES
    static var hurried: Bool { Residents.restless }

    init(_ home: Backdrop) {
        self.home = home
        air.frame = CGRect(origin: .zero, size: home.size); air.zPosition = 16
        home.planted.addSublayer(air)
    }
    deinit { next?.cancel() }

    // MARK: For each game to fill in

    /// Puts everything where there's room.
    func arrange() {}
    /// Everyone back to where they stand between scenes.
    func settle() {}
    /// Starts the next scene, and says how long it takes. nil if there's nothing to do.
    func act() -> Double? { nil }
    /// How long to wait after a scene.
    func pause() -> Double { .random(in: 3...7) }
    /// Clicked. False if that's nothing of this game's.
    func press(at p: CGPoint) -> Bool { false }
    func touches(_ p: CGPoint) -> Bool { false }
    /// What would be in the air, for a picture: where, from the bottom left, and what.
    func caught() -> [(CGImage?, CGRect)] { [] }

    /// One scene by its name, for testing.
    func perform(_ scene: String) -> Double? { nil }

    // MARK: Running

    func place() {
        halt()
        still { arrange() }
        if isMoving { wait(first: true) }
    }

    func setMoving(_ on: Bool) {
        guard on != isMoving else { return }
        isMoving = on
        halt()
        if on { wait(first: true) }
    }

    /// Stops the scene and clears it away.
    func halt() {
        next?.cancel(); next = nil
        still { air.sublayers?.forEach { $0.removeFromSuperlayer() }; settle() }
    }

    func wait(first: Bool = false) {
        after(Self.hurried ? 0.2 : first ? .random(in: 1.5...3) : pause()) { me in me.go() }
    }

    func go() {
        guard isMoving else { return }
        halt()
        var long: Double?
        still { long = act() }
        guard let long else { return wait() }
        after(long + 0.05) { me in me.halt(); me.wait() }
    }

    /// Something was clicked and has `long` to play.
    func resume(after long: Double) { after(long + 0.05) { me in me.halt(); me.wait() } }

    private func after(_ seconds: Double, _ body: @escaping (GameStage) -> Void) {
        next?.cancel()
        let work = DispatchWorkItem { [weak self] in if let self, self.isMoving { body(self) } }
        next = work
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds, execute: work)
    }

    func still(_ body: () -> Void) { CATransaction.begin(); CATransaction.setDisableActions(true); body(); CATransaction.commit() }

    // MARK: Pieces

    func addPiece(_ picture: CGImage?, _ size: CGSize, z: Double) -> CALayer {
        let l = CALayer()
        l.contents = home?.lit(picture); l.anchorPoint = CGPoint(x: 0.5, y: 0); l.bounds = CGRect(origin: .zero, size: size); l.zPosition = z
        home?.planted.addSublayer(l); pieces.append(l)
        return l
    }

    /// At night they keep some light of their own, or nobody would see them.
    func visible(_ image: CGImage?) -> CGImage? {
        guard let home, home.isNight, let image, let dark = home.lit(image), let b = Brush(width: Double(image.width), height: Double(image.height), scale: 1) else { return home?.lit(image) }
        let w = Double(image.width), h = Double(image.height)
        b.draw(dark, x: 0, y: 0, width: w, height: h)
        b.ctx.setBlendMode(.sourceAtop); b.ctx.setAlpha(0.6); b.draw(image, x: 0, y: 0, width: w, height: h)
        return b.image
    }

    /// On the ground at `x`, `down` points below its edge. Pictures have five points under the feet.
    func spot(_ x: Double, down: Double = 8) -> CGPoint { pt(x, max(0, (home?.surface(x) ?? 0) - down) - 3) }

    /// Shows a picture for part of a scene. `at` is when it starts, `way` where it goes.
    @discardableResult
    func send(_ image: CGImage?, _ size: CGSize, at start: Double, for long: Double, way: Way, fade: [Double] = [1, 1], grow: [Double]? = nil, turn: Double? = nil, spin: Double = 0, z: Double = 0, hard: Bool = false) -> CALayer {
        let l = CALayer()
        l.contents = image; l.bounds = CGRect(origin: .zero, size: size); l.opacity = 0; l.zPosition = z; l.position = way.last ?? .zero
        if home?.style == .pixel { l.magnificationFilter = .nearest }
        if let turn { l.transform = CATransform3DMakeRotation(turn, 0, 0, 1) }
        var list: [CAAnimation] = []
        if way.count > 1 { let a = CAKeyframeAnimation(keyPath: "position"); a.values = way; list.append(a) }
        let f = CAKeyframeAnimation(keyPath: "opacity"); f.values = fade; if hard { f.calculationMode = .discrete }; list.append(f)
        if let grow { let g = CAKeyframeAnimation(keyPath: "transform.scale"); g.values = grow; list.append(g) }
        if spin != 0 { let s = CABasicAnimation(keyPath: "transform.rotation.z"); s.byValue = spin; list.append(s) }
        list.forEach { $0.duration = long }
        let all = CAAnimationGroup()
        all.animations = list; all.duration = long; all.beginTime = CACurrentMediaTime() + start
        l.add(all, forKey: "sent"); air.addSublayer(l)
        return l
    }
}

/// One actor's part in a scene: which picture it shows when, and where it is.
struct GamePart {
    private(set) var looks: [(at: Double, image: CGImage?)] = []
    private(set) var ways: [(at: Double, p: CGPoint)] = []
    private(set) var seen: [(at: Double, alpha: Double)] = []
    private(set) var turns: [(at: Double, right: Bool)] = []

    mutating func show(_ image: CGImage?, at t: Double) { looks.append((t, image)) }
    mutating func be(_ p: CGPoint, at t: Double) { ways.append((t, p)) }
    mutating func fade(to alpha: Double, at t: Double) { seen.append((t, alpha)) }
    mutating func face(right: Bool, at t: Double) { turns.append((t, right)) }
    /// The last thing that happens to it.
    var end: Double { [looks.last?.at, ways.last?.at, seen.last?.at, turns.last?.at].compactMap { $0 }.max() ?? 0 }

    /// Plays it on `layer`, whose picture is on `body`. Both already look the way they will at the end.
    func play(on layer: CALayer, body: CALayer, long: Double) {
        func keys(_ path: String, _ list: [(Double, Any)], hard: Bool) -> CAKeyframeAnimation {
            let a = CAKeyframeAnimation(keyPath: path)
            // Whatever comes first holds from the start, and the last thing to the end.
            var all = list.sorted { $0.0 < $1.0 }
            if let f = all.first, f.0 > 0 { all.insert((0, f.1), at: 0) }
            if let l = all.last, !hard, l.0 < long { all.append((long, l.1)) }
            a.values = all.map(\.1); a.keyTimes = all.map { NSNumber(value: min(1, $0.0 / long)) }
            if hard { a.calculationMode = .discrete; a.keyTimes?.append(1) }
            a.duration = long
            return a
        }
        if !looks.isEmpty { body.add(keys("contents", looks.compactMap { l in l.image.map { (l.at, $0) } }, hard: true), forKey: "looks") }
        if !turns.isEmpty { body.add(keys("transform", turns.map { ($0.at, NSValue(caTransform3D: CATransform3DMakeScale($0.right ? -1 : 1, 1, 1))) }, hard: true), forKey: "turns") }
        if !ways.isEmpty { layer.add(keys("position", ways.map { ($0.at, NSValue(point: $0.p)) }, hard: false), forKey: "ways") }
        if !seen.isEmpty { layer.add(keys("opacity", seen.map { ($0.at, $0.alpha) }, hard: false), forKey: "seen") }
    }
}

extension CGImage {
    var mirrored: CGImage? {
        guard let b = Brush(width: Double(width), height: Double(height), scale: 1) else { return nil }
        b.ctx.translateBy(x: Double(width), y: 0); b.ctx.scaleBy(x: -1, y: 1)
        b.draw(self, x: 0, y: 0, width: Double(width), height: Double(height))
        return b.image
    }
}
