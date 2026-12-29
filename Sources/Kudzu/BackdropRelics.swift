import AppKit

/// What cleared files left on the ground of one display.
extension Backdrop {
    /// A file that was at `x` has been dealt with. Its relic comes up as near to there as there's room.
    func leave(days: Int, near x: Double, seed: UInt32 = .random(in: 1 ... .max)) { leave([(days, x, seed)]) }

    /// The same for many at once. Only those that stay are drawn.
    func leave(_ files: [(days: Int, x: Double, seed: UInt32)]) {
        let free = spans()
        guard effects.contains(.relics), !free.isEmpty else { return }
        let width: Double = size.width
        // Which ones stay doesn't depend on where they stand.
        let new: [Relic] = files.map { f in
            let part: Double = f.x / width
            return Relic(x: part, down: Double(f.seed % 9), days: f.days, seed: f.seed)
        }
        let kept: [Relic] = new.reduce(garden.relics) { Relic.adding($1, to: $0) }
        let old: [Relic] = garden.relics.filter { kept.contains($0) }
        let trees: [Double] = props.filter { !$0.1.isHidden }.map { Double($0.1.frame.midX) }
        let removed: [Double] = garden.removedRelics.map { $0.x * width }
        var taken: [Double] = old.map { $0.x * width }, placed: [Relic] = []
        for r in new where kept.contains(r) {
            let from: Double = r.x * width
            guard let spot = Self.spot(near: from, in: free, taken: taken, behind: trees + standingPieces + removed) else { continue }
            taken.append(spot)
            placed.append(Relic(x: spot / width, down: r.down, days: r.days, seed: r.seed))
        }
        garden.add(placed)
        showRelics()
        guard !calm else { return }
        for (r, l) in relics where !l.isHidden && placed.contains(r) { rise(l) }
    }

    private func rise(_ l: CALayer) {
        // Pushed up out of the ground.
        let rise = CABasicAnimation(keyPath: "position.y")
        rise.fromValue = l.position.y - l.bounds.height; rise.toValue = l.position.y
        rise.duration = 1.4; rise.timingFunction = CAMediaTimingFunction(name: .easeOut)
        let fade = CABasicAnimation(keyPath: "opacity")
        fade.fromValue = 0; fade.toValue = 1; fade.duration = 0.5
        l.add(rise, forKey: "rise"); l.add(fade, forKey: "fade")
        for wait in [0.0, 0.35, 0.7] {
            DispatchQueue.main.asyncAfter(deadline: .now() + wait) { [weak self, weak l] in if let self, let l { self.toss(from: pt(l.frame.midX + .random(in: -20...20), l.frame.minY + 10), count: 5, power: 0.7) } }
        }
    }

    /// Where a game's crates and such are.
    var standingPieces: [Double] { (game?.pieces ?? []).filter { !$0.isHidden }.map { Double($0.position.x) } }

    /// Clear of the others while that's possible, and of trees and such if it can be. Then wherever they're furthest apart.
    static func spot(near x: Double, in spans: [ClosedRange<Double>], taken: [Double], behind: [Double] = []) -> Double? {
        let all = spans.flatMap { Array(stride(from: $0.lowerBound, through: $0.upperBound, by: 8)) }
        func room(_ s: Double) -> Double { taken.map { abs($0 - s) }.min() ?? .infinity }
        let free = all.filter { room($0) >= 78 }, open = free.filter { s in !behind.contains { abs($0 - s) < 60 } }
        return (open.isEmpty ? free : open).min { abs($0 - x) < abs($1 - x) } ?? all.max { room($0) < room($1) }
    }

    private func place(_ r: Relic) -> CGRect {
        let x = size.width * r.x, w = RelicPainter.size.width, h = RelicPainter.size.height
        return CGRect(x: x - w / 2, y: max(0, surface(x) - 7 - r.down), width: w, height: h)
    }

    /// Matches the layers to what's been left, and keeps them clear of icons.
    func showRelics() {
        let list = effects.contains(.relics) ? garden.relics : []
        CATransaction.begin(); CATransaction.setDisableActions(true)
        relics = relics.filter { r, l in
            if list.contains(r) { return true }
            l.removeFromSuperlayer(); return false
        }
        relics = list.map { r in
            let l = relics.first { $0.0 == r }?.1 ?? {
                let l = CALayer()
                l.contents = lit(RelicPainter.picture(r.rank, scene, seed: r.seed, style: style, scale: pixelsPerPoint))
                l.anchorPoint = CGPoint(x: 0.5, y: 0)
                planted.addSublayer(l)
                return l
            }()
            let frame = place(r)
            l.bounds = CGRect(origin: .zero, size: frame.size); l.position = pt(frame.midX, frame.minY)
            l.zPosition = r.down - 10   // behind the animals and what's planted
            l.isHidden = iconFrames.contains { $0.insetBy(dx: -4, dy: -34).intersects(frame.insetBy(dx: 14, dy: 6)) }
            return (r, l)
        }
        CATransaction.commit()
    }
}
