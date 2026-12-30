import AppKit

/// When the scenery may move. The raw values are saved, so they stay as they are.
enum Motion: String, CaseIterable {
    case always, whenFree, never
    var title: String { [.always: "Always moving", .whenFree: "Rest while I work", .never: "Always still"][self]! }
}

/// Whether someone is busy in another app, or at the desktop.
final class Attention {
    /// How long another app has to be in use first.
    // For testing: open … --args -patience 2
    static var patience: Double { let p = UserDefaults.standard.double(forKey: "patience"); return p > 0 ? p : 20 }

    private(set) var isWorking = false
    var onChange: () -> Void = {}
    private let patience: Double, atDesktop: () -> Bool
    private var timer: Timer?, token: NSObjectProtocol?

    init(patience: Double = Attention.patience, atDesktop: @escaping () -> Bool = Attention.desktopInFront) {
        self.patience = patience; self.atDesktop = atDesktop
    }
    deinit { stop() }

    /// Finder is the desktop, and our own windows are for looking at the scenery.
    static func desktopInFront() -> Bool {
        guard let app = NSWorkspace.shared.frontmostApplication else { return true }
        return app == .current || isDesktop(app.bundleIdentifier)
    }
    /// Not every program has an id. One without is somewhere to work too.
    static func isDesktop(_ id: String?) -> Bool { id == "com.apple.finder" }

    func start() {
        guard token == nil else { return }
        token = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] _ in self?.look() }
        look()
    }

    func stop() {
        token.map(NSWorkspace.shared.notificationCenter.removeObserver); token = nil
        timer?.invalidate(); timer = nil
        isWorking = false
    }

    /// Another app came to the front.
    func look() {
        if atDesktop() { timer?.invalidate(); timer = nil; set(false) } else if !isWorking, timer == nil { wait() }
    }

    /// The pointer is on the ground.
    func reached() {
        guard token != nil || timer != nil || isWorking, !atDesktop() else { return }
        set(false)
        // Moving about there keeps it awake, without a new timer for every step.
        if let timer { if timer.fireDate.timeIntervalSinceNow < patience * 0.8 { timer.fireDate = Date().addingTimeInterval(patience) } } else { wait() }
    }

    private func wait() {
        let t = Timer(timeInterval: patience, repeats: false) { [weak self] _ in
            guard let self else { return }
            self.timer = nil
            self.set(!self.atDesktop())
        }
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    private func set(_ on: Bool) {
        guard on != isWorking else { return }
        isWorking = on
        onChange()
    }
}
