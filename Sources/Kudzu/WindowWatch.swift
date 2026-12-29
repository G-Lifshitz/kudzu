import AppKit

/// Knows where windows are, for whatever sits on them or is hidden by them. One look serves both.
final class WindowWatch {
    var onLook: ([OpenWindow]) -> Void = { _ in }
    /// Seconds between looks. nil is off.
    private(set) var pace: Double?
    private var timer: Timer?, mouse: Any?, tokens: [NSObjectProtocol] = [], lastLook = Date.distantPast

    func run(every seconds: Double?) {
        guard seconds != pace else { return }
        let was = pace
        pace = seconds
        timer?.invalidate(); timer = nil
        guard let seconds else { return stop() }
        let t = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in self?.look() }
        t.tolerance = seconds / 5
        RunLoop.main.add(t, forMode: .common)
        timer = t
        if was == nil { listen() }
        look()
    }

    func look() {
        guard pace != nil else { return }
        lastLook = Date()
        let screens = NSScreen.screens.map(\.frame.size)
        onLook(WindowTops.openWindows(largest: CGSize(width: screens.map(\.width).min() ?? 1000, height: screens.map(\.height).min() ?? 700)))
    }

    private func listen() {
        // At once while something is being dragged, and after a click that may have closed something.
        mouse = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged, .leftMouseUp]) { [weak self] e in
            guard let self, Date().timeIntervalSince(self.lastLook) > 0.05 else { return }
            self.look()
            if e.type == .leftMouseUp { self.lookSoon() }
        }
        let desk = NSWorkspace.shared.notificationCenter
        tokens = [NSWorkspace.didActivateApplicationNotification, NSWorkspace.didHideApplicationNotification, NSWorkspace.didUnhideApplicationNotification,
                  NSWorkspace.didTerminateApplicationNotification, NSWorkspace.activeSpaceDidChangeNotification].map { name in
            desk.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in self?.lookSoon() }
        }
    }

    /// Once macOS is done sliding windows about.
    private func lookSoon() { DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { [weak self] in self?.look() } }

    private func stop() {
        mouse.map(NSEvent.removeMonitor); mouse = nil
        tokens.forEach(NSWorkspace.shared.notificationCenter.removeObserver); tokens = []
    }
}
