import AppKit

/// A window with the scenic background on one display: above the wallpaper, below the desktop
/// icons. Every click goes through it, and the wallpaper itself is never touched.
final class BackgroundWindow: NSPanel {
    /// Just under Finder's icons. The wallpaper and what macOS puts right above it are lower still.
    static let level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) - 1)
    private let picture = CALayer()
    private(set) var vista: Vista?

    init(frame: CGRect) {
        super.init(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        // Nothing shows through, so macOS needn't draw the wallpaper behind it.
        isOpaque = true
        backgroundColor = .black
        hasShadow = false
        hidesOnDeactivate = false
        ignoresMouseEvents = true
        isReleasedWhenClosed = false
        animationBehavior = .none
        level = Self.level
        collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle, .fullScreenNone]
        setFrame(frame, display: false)
        let view = NSView(frame: CGRect(origin: .zero, size: frame.size))
        view.wantsLayer = true
        view.setAccessibilityElement(false)
        contentView = view
        picture.frame = view.bounds; picture.masksToBounds = true
        view.layer?.addSublayer(picture)
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    /// Draws only if something changed. nil lets go of the pictures.
    func show(_ new: Vista?, fading: Bool = false) {
        guard new != vista else { return }
        let was = vista
        vista = new
        CATransaction.begin(); CATransaction.setDisableActions(true)
        defer { CATransaction.commit() }
        // The light changes slowly; a new scenery comes at once.
        if fading, let was, let new, was.scene == new.scene, was.style == new.style, was.size == new.size {
            let fade = CATransition(); fade.type = .fade; fade.duration = 1.5
            picture.add(fade, forKey: "light")
        }
        picture.sublayers = new?.pieces().map { p in
            let l = CALayer()
            l.contents = p.image; l.contentsGravity = .resize
            if p.blocky { l.magnificationFilter = .nearest }
            // Pieces count from the top, layers from the bottom.
            l.frame = CGRect(x: p.frame.minX, y: picture.bounds.height - p.frame.maxY, width: p.frame.width, height: p.frame.height)
            return l
        }
    }
}

/// Keeps one background on every display, or none at all.
final class BackgroundKeeper {
    struct Display: Equatable { let frame: CGRect, floor: Double, pixelsPerPoint: Double }

    private(set) var windows: [(display: Display, window: BackgroundWindow)] = []
    /// Tests keep their windows off the screen.
    private let present: (NSWindow) -> Void
    init(present: @escaping (NSWindow) -> Void = { $0.orderFrontRegardless() }) { self.present = present }

    /// nil takes it away, and the wallpaper is simply there again.
    func show(_ look: (scene: Scene, style: ArtStyle, world: World)?, on displays: [Display], fading: Bool = false) {
        let was = windows
        windows = look == nil ? [] : displays.map { d in
            // The Dock may have moved, but the display is the same one.
            (d, was.first { $0.display.frame == d.frame && $0.display.pixelsPerPoint == d.pixelsPerPoint }?.window ?? BackgroundWindow(frame: d.frame))
        }
        if let look {
            for (d, w) in windows {
                w.show(Vista(scene: look.scene, style: look.style, size: d.frame.size, floor: d.floor, pixelsPerPoint: d.pixelsPerPoint, light: look.world.light, thirsty: look.world.thirsty), fading: fading)
                if !was.contains(where: { $0.window === w }) { present(w) }
            }
        }
        for (_, w) in was where !windows.contains(where: { $0.window === w }) { w.show(nil); w.orderOut(nil) }
    }
}

extension BackgroundKeeper.Display {
    init(_ screen: NSScreen) { self.init(frame: screen.frame, floor: max(0, screen.visibleFrame.minY - screen.frame.minY), pixelsPerPoint: screen.backingScaleFactor) }
}
