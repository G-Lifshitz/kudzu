import AppKit

/// What cleared files left on the ground of one display.
extension Backdrop {
    /// A file that was at `x` has been dealt with. Its relic comes up as near to there as there's room.
    func leave(days: Int, near x: Double, seed: UInt32 = .random(in: 1 ... .max)) {
        let taken: [Double] = garden.relics.map { $0.x * Double(size.width) }
        let trees: [Double] = props.filter { !$0.1.isHidden }.map { Double($0.1.frame.midX) } + standingPieces + garden.removedRelics.map { $0.x * Double(size.width) }
        guard effects.contains(.relics), let spot = Self.spot(near: x, in: spans(), taken: taken, behind: trees) else { return }
        let new = Relic(x: spot / size.width, down: Double(seed % 9), days: days, seed: seed)
        garden.add(new)
        showRelics()
        // On full ground a plain one may not have been kept.
        guard !calm, let (last, l) = relics.last, last == new, !l.isHidden else { return }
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
