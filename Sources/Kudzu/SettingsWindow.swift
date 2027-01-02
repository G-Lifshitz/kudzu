import SwiftUI

/// One window of one size, with its pages down the side.
final class SettingsWindow: NSWindow {
    enum Page: String, CaseIterable {
        case scenery = "Scenery", files = "Old Files", play = "Play", mac = "Your Mac", energy = "Energy", general = "General"
        var symbol: String { [.scenery: "photo", .files: "leaf", .play: "cursorarrow.click", .mac: "moon.stars", .energy: "bolt", .general: "gearshape"][self]! }
    }

    /// Which page is open.
    final class Place: ObservableObject {
        @Published var page: Page { didSet { onChange() } }
        var onChange: () -> Void = {}
        init(_ page: Page) { self.page = page }
    }

    static let size = NSSize(width: 880, height: 690)
    let place: Place, meter = EnergyMeter()
    private var watcher: NSObjectProtocol?

    init(settings: Settings, page: Page = .scenery) {
        place = Place(page)
        super.init(contentRect: .zero, styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        // The side goes all the way up, as in other apps. The title is still there for VoiceOver and the Window menu.
        titlebarAppearsTransparent = true; titleVisibility = .hidden; isMovableByWindowBackground = true
        let host = NSHostingController(rootView: SettingsView(settings: settings, place: place, meter: meter))
        host.sizingOptions = []
        contentViewController = host
        // A small screen gets a shorter window, and its pages scroll.
        let room = (NSScreen.main?.visibleFrame.height ?? 1000) - 20
        setContentSize(NSSize(width: Self.size.width, height: min(Self.size.height, room)))
        place.onChange = { [weak self] in self?.turned() }
        meter.isWatched = { [weak self] in self?.isMeasuring ?? false }
        watcher = NotificationCenter.default.addObserver(forName: NSWindow.didChangeOcclusionStateNotification, object: self, queue: .main) { [weak self] _ in self?.measure() }
        turned()
        center()
    }

    deinit { watcher.map(NotificationCenter.default.removeObserver) }

    /// The window is named after its page, as in other apps.
    private func turned() { title = place.page.rawValue; measure() }

    /// Only while the page is open.
    private var isMeasuring: Bool { isVisible && place.page == .energy }
    private func measure() { if isMeasuring { meter.start() } else { meter.stop() } }

    override func close() { super.close(); meter.stop() }
}

struct SettingsView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var place: SettingsWindow.Place
    let meter: EnergyMeter
    static let side = 184.0, edge = 20.0
    /// What there is for a page.
    static let wide = SettingsWindow.size.width - side - 1 - edge * 2

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 3) {
                ForEach(Array(SettingsWindow.Page.allCases.enumerated()), id: \.element) { i, p in
                    entry(p).keyboardShortcut(KeyEquivalent(Character("\(i + 1)")), modifiers: .command)
                }
                Spacer(minLength: 0)
            }
            .padding(12).padding(.top, 28).frame(width: Self.side).background(Color.primary.opacity(0.045))
            Divider()
            ScrollView(.vertical) {
                VStack(alignment: .leading, spacing: 16) { page }
                    .padding(Self.edge).frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .id(place.page)   // each starts at its top
        }
        .ignoresSafeArea()
        .background(Color(nsColor: .windowBackgroundColor).ignoresSafeArea())
    }

    @ViewBuilder private var page: some View {
        switch place.page {
        case .scenery: SceneryPage(settings: settings)
        case .files: FilesPage(settings: settings)
        case .play: PlayPage(settings: settings)
        case .mac: MacPage(settings: settings)
        case .energy: EnergyPage(settings: settings, meter: meter)
        case .general: GeneralPage(settings: settings)
        }
    }

    private func entry(_ p: SettingsWindow.Page) -> some View {
        let on = place.page == p
        return Button { place.page = p } label: {
            HStack(spacing: 9) { Image(systemName: p.symbol).frame(width: 20).accessibilityHidden(true); Text(p.rawValue); Spacer(minLength: 0) }
                .padding(.horizontal, 10).frame(height: 32)
                .foregroundStyle(on ? Color.white : .primary)
                .background(RoundedRectangle(cornerRadius: 8).fill(on ? Color.accentColor : .clear)).contentShape(Rectangle())
        }
        .buttonStyle(.plain).accessibilityLabel(p.rawValue).accessibilityAddTraits(on ? .isSelected : [])
    }
}
