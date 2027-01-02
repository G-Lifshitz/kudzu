import SwiftUI

// MARK: Scenery

/// What you pick is what you see, large, and every part of it is one click away.
struct SceneryPage: View {
    @ObservedObject var settings: Settings
    private static let high = 236.0

    var body: some View {
        hero
        strip
        HStack {
            Picker("Style", selection: $settings.style) { ForEach(ArtStyle.allCases, id: \.self) { Text($0.title).tag($0) } }.pickerStyle(.segmented).fixedSize()
            Spacer()
            Toggle("Scenic background", isOn: $settings.background).toggleStyle(.switch).controlSize(.small).help("Covers your wallpaper while Kudzu is open.")
        }
        Divider()
        parts("In the picture", Effect.byDay)
        parts("After dark", Effect.byNight)
    }

    private var hero: some View {
        let scene = settings.scenery.scene()
        return Image(nsImage: desktop).resizable().frame(width: SettingsView.wide, height: Self.high)
            .overlay(alignment: .topLeading) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(settings.scenery == .seasonal ? "Automatic: \(scene == .snow ? "Winter" : "\(scene)".capitalized)" : settings.scenery.title).font(.system(size: 22, weight: .bold))
                    if !settings.background { Text("On your own wallpaper").font(.callout).fontWeight(.medium) }
                }
                .foregroundStyle(.white).shadow(color: .black.opacity(0.7), radius: 4, y: 1).padding(16)
            }
            .clipShape(RoundedRectangle(cornerRadius: 12)).overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.12)))
            .accessibilityElement(children: .ignore).accessibilityLabel("What \(settings.scenery.title) looks like")
    }

    private var desktop: NSImage {
        let size = CGSize(width: 1180, height: (1180 * Self.high / SettingsView.wide).rounded()), scene = settings.scenery.scene()
        return Sketch.hero.picture("\(scene) \(settings.style) \(settings.background) \(settings.switches.off.sorted())") {
            let icons = [3, 40, 130].enumerated().map { i, days in Postcard.Icon(what: .file(.folder), frame: CGRect(x: 1080, y: 24 + Double(i) * 112, width: 64, height: 64), days: settings.effects.contains(.growth) ? days : nil, seed: UInt32(i + 5)) }
            return Postcard(size: size, icons: icons, scene: scene, style: settings.style, world: World(), effects: settings.effects, scenic: settings.background).image(pixelsPerPoint: 1.2)
        }
    }

    // MARK: The choice

    private var strip: some View {
        let all = Scenery.places + Scenery.seasons, row = 5
        return VStack(spacing: 10) {
            ForEach(Array(stride(from: 0, to: all.count, by: row)), id: \.self) { from in
                HStack(alignment: .top, spacing: 9) {
                    ForEach(all[from..<min(from + row, all.count)], id: \.self) { card($0) }
                    ForEach(0..<max(0, from + row - all.count), id: \.self) { _ in Color.clear.frame(maxWidth: .infinity, maxHeight: 1) }
                }
            }
        }
    }

    private func card(_ s: Scenery) -> some View {
        let on = settings.scenery == s
        return Button { settings.scenery = s } label: {
            VStack(spacing: 4) {
                Image(nsImage: picture(s)).resizable().aspectRatio(172 / 104, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 7))
                    .overlay(RoundedRectangle(cornerRadius: 7).strokeBorder(on ? Color.accentColor : .primary.opacity(0.12), lineWidth: on ? 3 : 1))
                Text(s.title).font(.caption).fontWeight(on ? .semibold : .regular).lineLimit(1)
            }
            .frame(maxWidth: .infinity).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(s == .seasonal ? "Follows the seasons" : "")
        .accessibilityLabel(s.title).accessibilityAddTraits(on ? .isSelected : [])
    }

    private func picture(_ s: Scenery) -> NSImage {
        let w = 172.0, h = 104.0, style = settings.style
        return Sketch.cards.picture("\(s) \(style)") {
            func one(_ scene: Scene) -> CGImage? { BackdropPainter.preview(scene, style: style, width: w, height: h, scale: 2) }
            guard s == .seasonal else { return one(s.scene()) }
            // A slice of every season.
            guard let b = Brush(width: w, height: h, scale: 2) else { return nil }
            for (i, scene) in [Scene.snow, .spring, .summer, .autumn].enumerated() {
                guard let p = one(scene) else { continue }
                b.isolated { b.ctx.clip(to: CGRect(x: w / 4 * Double(i), y: 0, width: w / 4, height: h)); b.draw(p, x: w / 4 * Double(i) - w * 0.1, y: 0, width: w, height: h) }
            }
            return b.image
        }
    }

    // MARK: Its parts

    private func parts(_ title: String, _ list: [Effect]) -> some View {
        let scene = settings.scenery.scene()
        return HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(title).fontWeight(.semibold).frame(width: 92, alignment: .leading)
            Flow(gap: 7) { ForEach(list.filter { $0.name(in: scene) != nil }, id: \.self) { chip($0, $0.name(in: scene)!) } }
        }
    }

    private func chip(_ e: Effect, _ name: String) -> some View {
        let on = settings.switches.isOn(e), also = settings.switches.also(e).compactMap { $0.title(in: settings.scenery.scene()) }
        return Button { if on { settings.switches[e] = false } else { settings.switches.turnOn(e) } } label: {
            HStack(spacing: 5) {
                Image(systemName: on ? "checkmark" : "plus").font(.system(size: 9, weight: .bold)).foregroundStyle(on ? Color.accentColor : .secondary)
                Text(name).font(.callout)
            }
            .padding(.horizontal, 10).frame(height: 25)
            .foregroundStyle(on ? .primary : .secondary)
            .background(Capsule().fill(on ? Color.accentColor.opacity(0.2) : .primary.opacity(0.06))).contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(on || also.isEmpty ? "" : "Also turns on \(also.joined(separator: " and "))")
        .accessibilityLabel(name).accessibilityValue(on ? "On" : "Off")
    }
}

extension Switches {
    /// What else has to go on for this one to work.
    func also(_ e: Effect) -> [Effect] { e.needs.flatMap { also($0) + (self[$0] ? [] : [$0]) }.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
    /// With everything it can't do without.
    mutating func turnOn(_ e: Effect) { for n in also(e) + [e] { self[n] = true } }
}

// MARK: Old files

struct FilesPage: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Heading("What happens to a file you ignore", "Nothing is ever done to the file itself. It's only drawn on top.")
        HStack(spacing: 0) {
            ForEach(Array(Self.steps.enumerated()), id: \.offset) { i, step in
                VStack(spacing: 2) { Image(nsImage: picture(i)).resizable().frame(width: 124, height: 124); Text(step.0).font(.callout).fontWeight(.medium) }.frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 14).background(RoundedRectangle(cornerRadius: 12).fill(.primary.opacity(0.05))).accessibilityHidden(true)
        Tiles {
            Tile(settings, .growth, "Grow plants on old files", settings.scenery.scene().dressesFreshFiles ? "Every file gets a little. The rest starts after a week without use." : "Starts when you haven't used a file for a week.", "leaf")
            Tile(settings, .vines, "Vines from file to file", "Between files you haven't used for a month.", "point.topleft.down.curvedto.point.bottomright.up")
            Tile(settings, .bloom, "Flowers when you clean up", "When you open, move or delete an overgrown file.", "sparkles")
            Tile(settings, .peeks, "Animals", "One moves in after three months.", "pawprint")
            Tile(settings, .relics, "Leave something behind", "Old stones or ruins, where an old file was.", "archivebox")
        }
    }

    private static let steps: [(String, Int)] = [("Today", 0), ("A week", 10), ("A month", 45), ("Three months", 130), ("You clean up", 130)]

    private func picture(_ i: Int) -> NSImage {
        let scene = settings.scenery.scene(), on = settings.effects, style = settings.style
        return Sketch.files.picture("\(i) \(scene) \(style) \(on.contains(.growth)) \(on.contains(.bloom)) \(on.contains(.peeks))") {
            let last = i == Self.steps.count - 1, p = PlantPainter.padding
            guard let look = StandIn.file(.folder).look(), let b = Brush(size: PlantPainter.box, origin: p, scale: 2) else { return nil }
            b.draw(look.image, x: 0, y: 0, size: 64)
            let bare = last && !on.contains(.bloom)
            guard on.contains(.growth), !bare, Self.steps[i].1 > 0 || scene.dressesFreshFiles else { return b.image }
            PlantPainter.image(Plant(seed: 11, shape: look.shape), days: Self.steps[i].1, style: style, scene: scene, scale: 2, moment: last ? .bloom(t: 0.3, squirrel: on.contains(.peeks)) : .still).map { b.draw($0, x: -p, y: -p, size: PlantPainter.box) }
            return b.image
        }
    }
}

// MARK: Play

struct PlayPage: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Heading("With the mouse", "On the strip of ground along the bottom. Your files always come first.")
        Tiles {
            Tile(settings, .plant, "Click the ground to plant", "Click a plant again to remove it.", "leaf")
            Tile(settings, .shake, "Click things to move them", "Shake trees, kick the ball, wake sleeping animals.", "hand.tap")
            Tile(settings, .feed, "Feed the animals", "Right-click the ground, or shake a tree.", "fork.knife")
            Tile(settings, .brush, "Plants sway", "When the pointer brushes past them.", "wind")
            Tile(settings, .finds, "Rare finds", "Now and then one turns up. Click it to add it to your Journal.", "star")
        }
        Heading("On your windows", "Along the top of windows that stay still.").padding(.top, 8)
        Tiles {
            Tile(settings, .settle, "Snow and leaves pile up", "They fall off when you move the window.", "snowflake")
            Tile(settings, .land, "Snow and leaves fall", "Just above each window.", "cloud.snow")
            Tile(settings, .run, "Animals run along the top", "They come by every few minutes.", "hare")
            Tile(settings, .hop, "Animals jump between windows", "When another window is close enough.", "arrow.up.forward")
        }
    }
}

// MARK: Your Mac

struct MacPage: View {
    @ObservedObject var settings: Settings

    var body: some View {
        Heading("Time of day", settings.effects.contains(.light) ? "The scenery follows the clock." : "It's always day now.")
        HStack(spacing: 10) {
            ForEach([(World.Light.dawn, "Morning"), (.day, "Day"), (.dusk, "Evening"), (.night, "Night")], id: \.1) { light, name in
                VStack(spacing: 5) {
                    Image(nsImage: picture(light)).resizable().aspectRatio(5 / 3, contentMode: .fit).clipShape(RoundedRectangle(cornerRadius: 9))
                        .overlay(RoundedRectangle(cornerRadius: 9).strokeBorder(.primary.opacity(0.12)))
                    Text(name).font(.callout)
                }
            }
        }
        .accessibilityHidden(true)
        Tiles { Tile(settings, .light, "Day and night", "Dawn and dusk go by the date. Kudzu never asks where you are.", "sun.max") }
        Heading("How your Mac is doing", "The scenery shows it, so you don't have to look it up.").padding(.top, 8)
        Tiles {
            Tile(settings, .battery, "Low battery", "Plants wilt until you plug in.", "battery.25")
            Tile(settings, .heat, "Hot or busy", "The volcano erupts, the snowman melts, and movement slows.", "thermometer")
            Tile(settings, .disk, "Disk almost full", "The ground gets overgrown.", "internaldrive")
            Tile(settings, .webs, "Not restarted for a week", "Cobwebs appear in the corners.", "power")
            Tile(settings, .party, "Back from a break", "The animals are having a party.", "gift")
        }
    }

    private func picture(_ light: World.Light) -> NSImage {
        let scene = settings.scenery.scene(), size = CGSize(width: 620, height: 372)
        return Sketch.times.picture("\(light) \(scene) \(settings.style) \(settings.switches.off.sorted())") {
            Postcard(size: size, icons: [], scene: scene, style: settings.style, world: World(light: light), effects: settings.effects, scenic: true).image(pixelsPerPoint: 0.6)
        }
    }
}

// MARK: General

struct GeneralPage: View {
    @ObservedObject var settings: Settings
    @State private var opensAtLogin = LoginItem.isOn
    @State private var isAsking = false

    var body: some View {
        HStack(spacing: 16) {
            Image(nsImage: NSApp?.applicationIconImage ?? NSImage()).resizable().frame(width: 72, height: 72).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Kudzu").font(.system(size: 22, weight: .bold))
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "–"). Nothing leaves your Mac.").foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 8)
        line("Open at login", LoginItem.isInstalled ? "Kudzu starts when your Mac does." : "Move the app to your Applications folder first.", "power") {
            Toggle("Open at login", isOn: Binding(get: { opensAtLogin }, set: { LoginItem.set($0); opensAtLogin = LoginItem.isOn })).labelsHidden().toggleStyle(.switch)
                .disabled(!LoginItem.isInstalled && !opensAtLogin)
        }
        line("Reset all settings", "What you planted and your Journal stay.", "arrow.counterclockwise") {
            Button("Restore Defaults…") { isAsking = true }
                .confirmationDialog("Reset all settings?", isPresented: $isAsking) { Button("Restore Defaults", role: .destructive) { settings.reset() } } message: { Text("Scenery, style and every switch go back to how they came.") }
        }
    }

    private func line(_ title: String, _ note: String, _ symbol: String, @ViewBuilder _ end: @escaping () -> some View) -> some View {
        Box { HStack(spacing: 12) { Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(Color.accentColor).frame(width: 24).accessibilityHidden(true); Words(title, note); Spacer(); end() } }
    }
}

extension Settings {
    func reset() { scenery = .jungle; style = .botanical; switches = Switches(); motion = .whenFree; background = false }
}

// MARK: Pieces

struct Words: View {
    let title: String, note: String
    init(_ title: String, _ note: String) { self.title = title; self.note = note }
    var body: some View { VStack(alignment: .leading, spacing: 2) { Text(title).fontWeight(.medium); Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) } }
}

struct Heading: View {
    let title: String, note: String
    init(_ title: String, _ note: String) { self.title = title; self.note = note }
    var body: some View {
        VStack(alignment: .leading, spacing: 2) { Text(title).font(.headline).accessibilityAddTraits(.isHeader); Text(note).font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true) }
    }
}

struct Box<Inside: View>: View {
    @ViewBuilder let inside: () -> Inside
    var body: some View { inside().padding(14).background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.05))) }
}

/// Two next to each other.
struct Tiles<Inside: View>: View {
    @ViewBuilder let inside: () -> Inside
    var body: some View { LazyVGrid(columns: [GridItem(.flexible(), spacing: 10, alignment: .top), GridItem(.flexible(), alignment: .top)], spacing: 10, content: inside) }
}

/// One switch. If something else keeps it off, it says what.
struct Tile: View {
    @ObservedObject var settings: Settings
    let effect: Effect, title: String, note: String, symbol: String
    init(_ settings: Settings, _ effect: Effect, _ title: String, _ note: String, _ symbol: String) { self.settings = settings; self.effect = effect; self.title = title; self.note = note; self.symbol = symbol }

    var body: some View {
        let missing = settings.switches.missing(effect), on = settings.switches.isOn(effect)
        HStack(alignment: .top, spacing: 11) {
            Image(systemName: symbol).font(.system(size: 17)).foregroundStyle(on ? Color.accentColor : .secondary).frame(width: 24, height: 20).accessibilityHidden(true)
            Words(title, missing.map { Self.hint($0, settings) } ?? note).opacity(missing == nil ? 1 : 0.6)
            Spacer(minLength: 0)
            Toggle(title, isOn: Binding(get: { on }, set: { settings.switches[effect] = $0 })).labelsHidden().toggleStyle(.switch).controlSize(.small).disabled(missing != nil)
        }
        .padding(12).frame(maxWidth: .infinity, minHeight: 74, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 10).fill(.primary.opacity(0.05)))
    }

    static func hint(_ e: Effect, _ settings: Settings) -> String { "Turn on “\(e.title(in: settings.scenery.scene()) ?? "")” first\(Effect.byDay.contains(e) ? ", in Scenery" : "")." }
}

extension Effect {
    /// What Settings calls it, for the ones other things depend on too.
    func title(in scene: Scene) -> String? {
        switch self {
        case .shake: return "Click things to move them"
        case .run: return "Animals run along the top"
        case .growth: return "Grow plants on old files"
        case .light: return "Day and night"
        default: return name(in: scene)
        }
    }
}

/// Words one after the other, on as many lines as they take.
struct Flow: Layout {
    let gap: Double
    private func places(_ wide: Double, _ views: Subviews) -> ([CGPoint], CGSize) {
        var x = 0.0, y = 0.0, high = 0.0, list: [CGPoint] = []
        for v in views {
            let s = v.sizeThatFits(.unspecified)
            if x > 0, x + s.width > wide { x = 0; y += high + gap }
            list.append(CGPoint(x: x, y: y)); x += s.width + gap; high = max(high, s.height)
        }
        return (list, CGSize(width: wide, height: y + high))
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize { places(proposal.width ?? 500, subviews).1 }
    func placeSubviews(in r: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (v, p) in zip(subviews, places(r.width, subviews).0) { v.place(at: CGPoint(x: r.minX + p.x, y: r.minY + p.y), proposal: .unspecified) }
    }
}

/// Pictures for these pages, drawn once each, or every switch would redraw them all. Only the last few are kept.
final class Sketch {
    static let hero = Sketch(2), cards = Sketch(50), files = Sketch(10), times = Sketch(8)
    private let most: Int
    private var kept: [(key: String, image: NSImage)] = []
    private init(_ most: Int) { self.most = most }

    func picture(_ key: String, _ draw: () -> CGImage?) -> NSImage {
        if let known = kept.first(where: { $0.key == key }) { return known.image }
        let new = draw().map { NSImage(cgImage: $0, size: NSSize(width: $0.width, height: $0.height)) } ?? NSImage()
        kept.append((key, new)); if kept.count > most { kept.removeFirst() }
        return new
    }
}
