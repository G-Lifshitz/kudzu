import SwiftUI

/// A normal Mac settings window: a toolbar with a few pages.
final class SettingsWindow: NSWindow {
    enum Page: String, CaseIterable {
        case general = "General", scenery = "Scenery", interaction = "Interaction", reactions = "Reactions", energy = "Energy"
        var symbol: String { [.general: "gearshape", .scenery: "photo", .interaction: "cursorarrow.click", .reactions: "moon.stars", .energy: "bolt"][self]! }
        var height: Double { [.general: 350, .scenery: 715, .interaction: 625, .reactions: 450, .energy: 740][self]! }
    }

    init(settings: Settings, page: Page = .general) {
        super.init(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        isReleasedWhenClosed = false
        toolbarStyle = .preference
        let tabs = Tabs(), meter = tabs.meter
        tabs.tabStyle = .toolbar
        for p in Page.allCases {
            let size = NSSize(width: 600, height: p.height)
            let host = NSHostingController(rootView: SettingsPage(settings: settings, page: p, meter: meter).frame(width: size.width, height: size.height))
            host.sizingOptions = []
            host.preferredContentSize = size
            let item = NSTabViewItem(viewController: host)
            item.label = p.rawValue
            item.image = NSImage(systemSymbolName: p.symbol, accessibilityDescription: nil)
            tabs.addTabViewItem(item)
        }
        tabs.selectedTabViewItemIndex = Page.allCases.firstIndex(of: page)!
        contentViewController = tabs
        setContentSize(NSSize(width: 600, height: page.height))
        title = page.rawValue
        center()
    }
}

/// The window is named after its page, as in other apps.
private final class Tabs: NSTabViewController {
    let meter = EnergyMeter()

    override func viewDidAppear() { super.viewDidAppear(); measure() }
    override func viewDidDisappear() { super.viewDidDisappear(); meter.stop() }

    /// Only while the page is open.
    private func measure() {
        func isOpen(_ me: Tabs) -> Bool { me.view.window?.isVisible == true && me.tabViewItems[me.selectedTabViewItemIndex].label == SettingsWindow.Page.energy.rawValue }
        meter.isWatched = { [weak self] in self.map(isOpen) ?? false }
        if isOpen(self) { meter.start() } else { meter.stop() }
    }

    override func tabView(_ tabView: NSTabView, didSelect item: NSTabViewItem?) {
        super.tabView(tabView, didSelect: item)
        item.map { view.window?.title = $0.label }
        measure()
    }
}

struct SettingsPage: View {
    @ObservedObject var settings: Settings
    let page: SettingsWindow.Page
    var meter = EnergyMeter()
    @State private var opensAtLogin = LoginItem.isOn

    var body: some View {
        Form {
            switch page {
            case .general: general
            case .scenery: scenery
            case .interaction: interaction
            case .reactions: reactions
            case .energy: EnergyPage(settings: settings, meter: meter) { e, title, cost in AnyView(row(e, title, cost: cost)) }
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Pages

    @ViewBuilder private var general: some View {
        Section {
            Toggle(isOn: Binding(get: { opensAtLogin }, set: { LoginItem.set($0); opensAtLogin = LoginItem.isOn })) {
                label("Open at login", LoginItem.isInstalled ? nil : "Move the app to your Applications folder first.")
            }
            .disabled(!LoginItem.isInstalled && !opensAtLogin)
        }
        Section("Old files") {
            row(.growth, "Grow plants on old files", settings.scenery.scene().dressesFreshFiles ? "Every file gets a little. The rest starts after a week without use." : "Starts when you haven't used a file for a week.")
            row(.vines, "Vines from file to file", "Between files you haven't used for a month. They go around the names.")
            row(.bloom, "Flowers when you clean up", "When you open, move or delete an overgrown file.")
            row(.relics, "Leave something behind", "When you deal with an overgrown file, old stones, bones or ruins turn up on the ground. The older the file, the bigger they are.")
            row(.peeks, "Animals", "One moves in after three months.")
        }
        Section {
            LabeledContent("Reset all settings") {
                Button("Restore Defaults") { settings.scenery = .jungle; settings.style = .botanical; settings.switches = Switches(); settings.motion = .whenFree; settings.background = false }
            }
        }
    }

    @ViewBuilder private var scenery: some View {
        let scene = settings.scenery.scene()
        Section {
            cards(Scenery.places)
            cards(Scenery.seasons)
            Picker("Style", selection: $settings.style) {
                ForEach(ArtStyle.allCases, id: \.self) { Text($0.title).tag($0) }
            }
            .pickerStyle(.segmented)
            Toggle(isOn: $settings.background) { label("Scenic background", "Covers your wallpaper while Kudzu is open.") }
        }
        Section("Show") { parts(Effect.byDay, scene) }
        Section("Show in the evening and at night") { parts(Effect.byNight, scene) }
    }

    @ViewBuilder private var interaction: some View {
        Section("Mouse") {
            row(.plant, "Click the ground to plant", "Click a plant again to remove it.")
            row(.shake, "Click things to move them", "Shake trees, kick the ball, wake sleeping animals.")
            row(.feed, "Feed the animals", "Right-click the ground, or shake a tree.")
            row(.brush, "Plants sway under the pointer")
        }
        Section("Journal") {
            row(.finds, "Rare finds", "Now and then one turns up on the ground. Click it to add it.")
        }
        Section("Windows") {
            row(.settle, "Snow and leaves pile up", "On top of windows that stay still.")
            row(.land, "Snow and leaves fall", "Just above each window.")
            row(.run, "Animals run along the top")
            row(.hop, "Animals jump between windows", "When another window is close enough.")
        }
    }

    @ViewBuilder private var reactions: some View {
        Section("Time of day") {
            row(.light, "Day and night", "The scenery follows the clock.")
        }
        Section("Your Mac") {
            row(.battery, "Low battery", "Plants wilt until you plug in.")
            row(.heat, "Hot or busy", "The volcano erupts, the snowman melts, and movement slows.")
            row(.disk, "Disk almost full", "The ground gets overgrown.")
            row(.webs, "Not restarted for a week", "Cobwebs appear in the corners.")
            row(.party, "Back from a break", "The animals are having a party.")
        }
    }

    // MARK: Pieces

    private func parts(_ list: [Effect], _ scene: Scene) -> some View {
        ForEach(list.filter { $0.name(in: scene) != nil }, id: \.self) { row($0, $0.name(in: scene)!) }
    }

    /// One switch. If something else keeps it off, it says what.
    private func row(_ e: Effect, _ title: String, _ note: String? = nil, cost: DrawingCost? = nil) -> some View {
        let missing = settings.switches.missing(e)
        return Toggle(isOn: Binding(get: { settings.switches.isOn(e) }, set: { settings.switches[e] = $0 })) {
            HStack {
                label(title, missing.map(hint) ?? note)
                if let cost { Spacer(); Text(cost.rawValue).foregroundStyle(.secondary).accessibilityLabel("Estimated cost: \(cost.rawValue)") }
            }
        }
        .disabled(missing != nil)
    }

    private func hint(_ e: Effect) -> String {
        let scene = settings.scenery.scene()
        switch e {
        case .shake: return "Turn on “Click things to move them” first."
        case .run: return "Turn on “Animals run along the top” first."
        case .growth: return "Turn on “Grow plants on old files” first."
        case .light: return page == .reactions ? "Turn on “Day and night” first." : "Turn on “Day and night” in Reactions first."
        default: return "Turn on “\(e.name(in: scene) ?? "")”\(page == .scenery ? "" : " in Scenery") first."
        }
    }

    private func label(_ title: String, _ note: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if let note { Text(note).font(.callout).foregroundStyle(.secondary) }
        }
    }

    // MARK: Sceneries

    private func cards(_ list: [Scenery]) -> some View {
        HStack(alignment: .top, spacing: 10) {
            ForEach(list, id: \.self) { s in card(s, picked: settings.scenery == s) }
            ForEach(list.count..<5, id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
        }
    }

    private func card(_ s: Scenery, picked: Bool) -> some View {
        Button { settings.scenery = s } label: {
            VStack(spacing: 5) {
                Image(nsImage: picture(s)).resizable().aspectRatio(172 / 112, contentMode: .fit)
                    .clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(picked ? Color.accentColor : .primary.opacity(0.12), lineWidth: picked ? 3 : 1))
                Text(s.title).font(.callout).fontWeight(picked ? .semibold : .regular)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(s == .seasonal ? "Follows the seasons" : "")
        .accessibilityLabel(s.title).accessibilityAddTraits(picked ? .isSelected : [])
    }

    /// Drawn once each, or every switch would redraw them all.
    private static var pictures: [String: NSImage] = [:]
    private func picture(_ s: Scenery) -> NSImage {
        let key = "\(s) \(settings.style)"
        if let known = Self.pictures[key] { return known }
        let new = draw(s)
        Self.pictures[key] = new
        return new
    }

    private func draw(_ s: Scenery) -> NSImage {
        let w = 172.0, h = 112.0, size = NSSize(width: w, height: h)
        func one(_ scene: Scene) -> NSImage? { BackdropPainter.preview(scene, style: settings.style, width: w, height: h, scale: 2).map { NSImage(cgImage: $0, size: size) } }
        guard s == .seasonal else { return one(s.scene()) ?? NSImage() }
        // A slice of every season.
        let slices = [Scene.snow, .spring, .summer, .autumn].compactMap(one)
        return NSImage(size: size, flipped: false) { _ in
            for (i, p) in slices.enumerated() {
                let part = NSRect(x: w / 4 * Double(i), y: 0, width: w / 4, height: h)
                p.draw(in: part, from: NSRect(x: w * 0.1, y: 0, width: w / 4, height: h), operation: .copy, fraction: 1)
            }
            return true
        }
    }
}
