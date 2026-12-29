import AppKit

/// What windows hide of one display. In the display's own coordinates.
struct Cover: Equatable {
    var windows: [CGRect] = []

    /// How much of `r` can be seen, from 0 to 1.
    func shows(_ r: CGRect, of screen: CGRect) -> Double {
        let r = r.intersection(screen)
        guard r.width > 0, r.height > 0 else { return 0 }
        var left = [r]
        for w in windows where w.intersects(r) {
            left = left.flatMap { Self.take(w, from: $0) }
            if left.isEmpty { return 0 }
        }
        return left.reduce(0) { $0 + Double($1.width * $1.height) } / Double(r.width * r.height)
    }

    /// The up to four pieces of `r` around `w`.
    private static func take(_ w: CGRect, from r: CGRect) -> [CGRect] {
        let c = r.intersection(w)
        guard c.width > 0, c.height > 0 else { return [r] }
        return [CGRect(x: r.minX, y: r.minY, width: r.width, height: c.minY - r.minY), CGRect(x: r.minX, y: c.maxY, width: r.width, height: r.maxY - c.maxY),
                CGRect(x: r.minX, y: c.minY, width: c.minX - r.minX, height: c.height), CGRect(x: c.maxX, y: c.minY, width: r.maxX - c.maxX, height: c.height)]
            .filter { $0.width > 0 && $0.height > 0 }
    }
}

/// Something that moves for ever, and everywhere it gets to.
struct Mover {
    let layer: CALayer, trail: [CGRect]
    /// How much of it has to show somewhere on its way to be worth moving.
    var least = 0.05
    /// Bits of it may still show when it rests, so it fades instead of hanging in the air.
    var fades = false
    /// Not in the layer with everything else that moves, so it has to be told to rest by itself.
    var apart = false

    /// The room between one point of its way and the next.
    static func trail(_ way: [CGPoint], _ size: CGSize) -> [CGRect] {
        zip(way, way.dropFirst()).map { a, b in
            CGRect(x: min(a.x, b.x), y: min(a.y, b.y), width: abs(a.x - b.x), height: abs(a.y - b.y)).insetBy(dx: -size.width / 2, dy: -size.height / 2)
        }
    }
}

extension CALayer {
    private static let restingKey = "kudzuResting", solidKey = "kudzuOpacity", fadeTime = 0.8
    var isResting: Bool { value(forKey: Self.restingKey) as? Bool ?? false }

    /// Stops everything in this layer where it is, or lets it go on from there.
    func rest(_ on: Bool, fading: Bool = false) {
        guard on != isResting else { return }
        setValue(on, forKey: Self.restingKey)
        guard fading else { return on ? pause() : resume() }
        if on {
            if value(forKey: Self.solidKey) == nil { setValue(opacity, forKey: Self.solidKey) }
            fade(to: 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.fadeTime) { [weak self] in
                guard let self, self.isResting else { return }
                CATransaction.begin(); CATransaction.setDisableActions(true)
                self.pause(); self.isHidden = true
                CATransaction.commit()
            }
        } else {
            isHidden = false; resume()
            fade(to: value(forKey: Self.solidKey) as? Float ?? 1)
        }
    }

    private func fade(to end: Float) {
        let a = CABasicAnimation(keyPath: "opacity")
        a.fromValue = presentation()?.opacity ?? opacity; a.toValue = end; a.duration = Self.fadeTime; a.slowly()
        opacity = end
        add(a, forKey: "rest")
    }

    private func pause() {
        guard speed != 0 else { return }
        let now = convertTime(CACurrentMediaTime(), from: nil)
        speed = 0; timeOffset = now
    }

    private func resume() {
        guard speed == 0 else { return }
        let then = timeOffset
        speed = 1; timeOffset = 0; beginTime = 0
        beginTime = convertTime(CACurrentMediaTime(), from: nil) - then
    }
}
