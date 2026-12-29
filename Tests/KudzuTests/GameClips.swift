import AppKit
import XCTest
@testable import Kudzu

/// A Games scenery while something goes on in it, seen through a camera. Never on a screen.
final class LiveStage {
    let back: Backdrop
    private let off: OffScreen, holder = CALayer(), zoom: Double
    private var from = 0.0, scene = 0

    /// `width` is how wide the desktop is, `zoom` how much bigger than on a Mac it's shown.
    init(_ scene: Scene, width: Double, zoom: Double) throws {
        let w = SocialClips.w, h = SocialClips.h, scale = SocialClips.scale, ground = 262.0
        self.zoom = zoom
        back = Backdrop(scene, .botanical, size: CGSize(width: width, height: h / zoom), floor: ground / zoom - 44, pixelsPerPoint: zoom * scale, effects: Effects.all.subtracting([.residents, .roller]))
        back.show([]) { $0 }
        back.setMoving(true)
        let sky = try XCTUnwrap(Brush(width: w, height: h, scale: scale)), behind = CALayer(), size = CGSize(width: w * scale, height: h * scale)
        BackdropPainter.sky(sky, scene, width: w, height: h)
        behind.contents = sky.image; behind.frame = CGRect(origin: .zero, size: size)
        holder.anchorPoint = .zero; holder.bounds = CGRect(origin: .zero, size: back.size)
        holder.transform = CATransform3DMakeScale(zoom * scale, zoom * scale, 1)
        holder.addSublayer(back.back); holder.addSublayer(back.front)
        guard let o = OffScreen([behind, holder], size: size, sky: .hex(0x000000)) else { throw XCTSkip("no Metal") }
        off = o
        Thread.sleep(forTimeInterval: 1.3)   // whatever drifts by has faded in
    }

    /// Starts a scene. They're made up as they go, so it's tried until `fits` likes how long one takes.
    func play(_ act: String, _ number: Int, fits: (Double) -> Bool = { _ in true }) {
        guard number != scene else { return }
        scene = number
        // The first one draws its pictures, which takes time that the next ones don't need.
        _ = back.game?.perform(act)
        var found = false
        for _ in 0..<400 where !found {
            from = CACurrentMediaTime()
            if let long = back.game?.perform(act) { found = fits(long) }
        }
        XCTAssertTrue(found, "no \(act) like that")
        CATransaction.flush()
    }

    /// The scene at `t`, with `middle` of the desktop in the middle.
    func draw(_ b: Brush, _ t: Double, middle: Double) {
        back.game?.still { holder.position = pt((SocialClips.w / 2 - middle * zoom) * SocialClips.scale, 0) }
        CATransaction.flush()
        if let p = off.picture(at: from + t) { b.draw(p, x: 0, y: 0, width: SocialClips.w, height: SocialClips.h) }
    }

    /// Where a spot on the desktop is in the video.
    func place(_ p: CGPoint, middle: Double) -> CGPoint { pt(SocialClips.w / 2 + (p.x - middle) * zoom, SocialClips.h - p.y * zoom) }

    private var looks: [PerchPainter.Pose: CGImage] = [:]
    /// The animal that lives here, on its feet at `x`. It looks left unless it's `turned`.
    func animal(_ b: Brush, _ pose: PerchPainter.Pose, x: Double, up: Double = 0, middle: Double, turned: Bool = false) {
        if looks[pose] == nil { looks[pose] = PerchPainter.runner(back.scene, pose, style: .botanical, scale: zoom * SocialClips.scale) }
        guard let a = looks[pose], let look = turned ? a.mirrored : a else { return }
        let s = PerchPainter.runnerSize, p = place(pt(x, back.surface(x) - 14 + up), middle: middle)
        b.draw(look, x: p.x - s.width * zoom / 2, y: p.y - s.height * zoom, width: s.width * zoom, height: s.height * zoom)
    }

    /// The dog runs up from the right, is at `stop` when it's `there`, and barks four times.
    func dog(_ b: Brush, _ t: Double, stop: Double, there: Double, middle: Double) {
        let gait = PerchPainter.gait(.blocks), left = max(0, there - t) * gait.speed * 1.25, q = left / gait.stride, bark = (t - there) / 0.42
        if left > 0 { return animal(b, PerchPainter.pose(.blocks, strides: q), x: stop + left, up: sin((q - q.rounded(.down)) * .pi) * gait.hop, middle: middle) }
        guard bark < 4 else { return animal(b, .stop, x: stop, middle: middle) }
        let part = bark - bark.rounded(.down)
        animal(b, part < 0.5 ? .eat : .stop, x: stop, up: 7 * sin(part * .pi), middle: middle)
    }
}

/// The three Games sceneries. KUDZU_CLIPS=folder swift test --filter SocialClips
extension SocialClips {
    private func folder(_ scene: Scene, _ name: String) throws -> Stage {
        try XCTSkipIf(ProcessInfo.processInfo.environment["KUDZU_CLIPS"] == nil, "no KUDZU_CLIPS")
        return try Stage(scene, [.init(name: name, x: 270, y: 300, size: 180)])
    }
    /// From one number to another, starting at `at`.
    static func slide(_ t: Double, at: Double, for long: Double, _ from: Double, _ to: Double) -> Double { glide((t - at) / long, pt(from, 0), pt(to, 0)).x }

    func testBombSite() throws {
        let s = try folder(.bombsite, "Old Projects"), live = try LiveStage(.bombsite, width: 900, zoom: 2.2), icon = try appIcon()
        let game = try XCTUnwrap(live.back.game as? Shootout), x = Double(game.covers[2].position.x) + 62, own = game.fighters[1].x
        // When it's on the ground, and when it goes off. It takes this long only if nobody stops it.
        let down = 0.2 + (x - 24 - own) / 150 + 1.3, bang = down + 9
        try film("7 bomb site", 13.5) { b, t in
            // He puts it down, then straight to the last seconds. At the end someone looks out from the right.
            let middle = Self.slide(t, at: 8.2, for: 1.1, x - 14, x + 96)
            live.play("bomb", 1) { abs($0 - bang - 4.6) < 0.01 }
            live.draw(b, t < 3.2 ? down - 0.4 + t : bang - 3.4 + t - 3.2, middle: middle)
            s.files(b, days: [400])
            Self.hook(b, t < 3.2 ? "I ignored one folder.\nNow there's a bomb." : t < 6.5 ? "You can click it\nto defuse it." : t < 7.4 ? "" : t < 9 ? "I was slow." : "Everyone's fine.\nThe folder isn't.")
            if t > 4.4, t < 8.4 { let goal = live.place(pt(x, live.back.surface(x) + 6), middle: middle), p = Self.glide((t - 4.4) / 2.5, pt(500, 900), pt(goal.x + 46, goal.y + 30)); Self.pointer(b, p.x, p.y) }
            Self.card(b, (t - 11) / 1, icon, "Free for Mac")
        }
    }

    func testBlocks() throws {
        let s = try folder(.blocks, "Misc"), live = try LiveStage(.blocks, width: 700, zoom: 1.8), icon = try appIcon()
        let door = Double(try XCTUnwrap(live.back.props.first).1.position.x)
        // Where the second one stops, and when it has seen enough of the dog.
        let stop = door + 153, fright = 5.69, dog = stop + 46, there = 4.95
        try film("8 blocks", 14.5) { b, t in
            let first = t < 7, at = first ? t + 0.5 : t - 7 + 3
            if first { live.play("grumble", 1) { $0 < 7.95 } } else { live.play("seenOff", 2) }
            let middle = first ? Self.slide(t, at: 2.2, for: 2, door + 82, door + 216) : Self.slide(at, at: fright, for: 1.2, door + 130, door + 84)
            live.draw(b, at, middle: middle)
            if !first { live.dog(b, at, stop: dog, there: there, middle: middle) }
            s.files(b, days: [400])
            Self.hook(b, t < 3.2 ? "I ignored one folder.\nIt has a portal now." : first ? "The dispenser\ndoesn't like visitors." : "Neither does the dog.")
            Self.card(b, (t - 12.2) / 1, icon, "Free for Mac")
        }
    }

    func testZombieLawn() throws {
        let s = try folder(.lawn, "Unsorted"), live = try LiveStage(.lawn, width: 760, zoom: 1.75), icon = try appIcon()
        let game = try XCTUnwrap(live.back.game as? LawnWatch), house = Double(try XCTUnwrap(game.mower).position.x), far = Double(game.graves[0].position.x)
        try film("9 zombie lawn", 14.2) { b, t in
            // Out of the ground, then the plants, then the mower.
            let part = t < 2.8 ? 0 : t < 7.4 ? 1 : 2
            if part < 2 { live.play("horde", 1) } else { live.play("mow", 2) }
            live.draw(b, [t + 2.6, t - 2.8 + 8.8, t - 7.4 + 8.3][part], middle: [min(far - 40, 760 - Self.w / 2 / 1.75), house + 196, Self.slide(t, at: 9.2, for: 1.3, house + 110, house + 230)][part])
            s.files(b, days: [400])
            Self.hook(b, ["I ignored one folder.\nNow there are zombies.", "The plants are\nhandling it.", "The mower doesn't\nstop for anyone."][part])
            Self.card(b, (t - 11.8) / 1, icon, "Free for Mac")
        }
    }
}
