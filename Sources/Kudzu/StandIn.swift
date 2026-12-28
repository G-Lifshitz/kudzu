import AppKit
import UniformTypeIdentifiers

/// What a picture for sharing shows in place of a real icon: only what kind of thing
/// it is. Previews and custom icons could give away what's inside.
enum StandIn: Hashable {
    case file(UTType)
    case stack, disk

    struct Look { let image: CGImage, shape: IconShape }

    /// Drawn the way macOS shows any file of this kind.
    func look() -> Look? {
        let image: CGImage?
        switch self {
        case .file(let type): image = Self.icon(type)
        case .disk: image = Self.drive()
        case .stack: image = Self.pile()
        }
        guard let image, let shape = IconShape(image) else { return nil }
        return Look(image: image, shape: shape)
    }

    private static func icon(_ type: UTType) -> CGImage? {
        var rect = CGRect(x: 0, y: 0, width: 128, height: 128)
        let hints: [NSImageRep.HintKey: Any] = [.ctm: AffineTransform(scale: 2)]
        return NSWorkspace.shared.icon(for: type).cgImage(forProposedRect: &rect, context: nil, hints: hints)
    }

    private static func drive() -> CGImage? {
        guard let b = Brush(size: 64, scale: 4) else { return nil }
        let box = CGPath(roundedRect: CGRect(x: 7, y: 14, width: 50, height: 38), cornerWidth: 6, cornerHeight: 6, transform: nil)
        let face = CGPath(roundedRect: CGRect(x: 7, y: 38, width: 50, height: 14), cornerWidth: 5, cornerHeight: 5, transform: nil)
        b.shadow(true, blur: 1.6, drop: 0.8, alpha: 0.35)
        b.fill(box, .hex(0xD9DDE3))
        b.shadow(false)
        b.fill(box, [(0, .hex(0xF1F3F6)), (1, .hex(0xC9CED6))], from: pt(0, 14), to: pt(0, 40))
        b.fill(face, [(0, .hex(0xA9B0BB)), (1, .hex(0x8C94A1))], from: pt(0, 38), to: pt(0, 52))
        b.circle(49, 45, 1.9, .hex(0x8CE07A))
        return b.image
    }

    /// A few sheets of paper, for a Stack.
    private static func pile() -> CGImage? {
        guard let b = Brush(size: 64, scale: 4) else { return nil }
        let sheet = CGPath(roundedRect: CGRect(x: -20, y: -26, width: 40, height: 52), cornerWidth: 3, cornerHeight: 3, transform: nil)
        for (turn, color) in [(-0.13, 0xD3D9E2), (0.1, 0xE6EAF0), (0, 0xFAFBFC)] as [(Double, UInt32)] {
            b.isolated {
                b.ctx.translateBy(x: 32, y: 32); b.ctx.rotate(by: turn)
                b.shadow(true, blur: 1.6, drop: 0.8, alpha: 0.35)
                b.fill(sheet, .hex(color))
            }
        }
        for (i, width) in [26.0, 22, 26, 16].enumerated() {
            let line = CGRect(x: 19, y: 18 + Double(i) * 8, width: width, height: 2.6)
            b.fill(CGPath(roundedRect: line, cornerWidth: 1.3, cornerHeight: 1.3, transform: nil), .hex(0xC3CBD6))
        }
        return b.image
    }
}
