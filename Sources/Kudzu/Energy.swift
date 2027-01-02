import SwiftUI

/// Roughly what macOS spends drawing something, going by tests on another Mac (see docs/energy.md).
/// macOS doesn't say what it spends on each app, let alone on each part of one.
enum DrawingCost: String {
    case low = "Low", medium = "Medium", high = "High"

    /// While it's the only thing moving: Low is under 2% of a processor core, High is 7% or more.
    /// Everything else keeps still and costs next to nothing. Animals on windows are a guess:
    /// they pass too rarely to measure.
    static func of(_ e: Effect, in scene: Scene) -> DrawingCost? {
        guard e.name(in: scene) != nil || Effects.windows.contains(e) else { return nil }
        switch e {
        case .drift: return scene == .snow ? .high : .medium
        case .butterflies, .fish, .fireflies, .roller, .land, .residents, .sleeper: return .medium
        case .run, .hop, .owl: return .low
        case .glow: return scene == .ocean ? .medium : nil
        default: return nil
        }
    }

    static func list(in scene: Scene) -> [(effect: Effect, cost: DrawingCost)] {
        let order: [Effect] = [.drift, .butterflies, .fish, .roller, .residents, .fireflies, .glow, .sleeper, .land, .owl, .run, .hop]
        return order.compactMap { e in of(e, in: scene).map { (e, $0) } }
    }
}

/// What Kudzu itself uses, as macOS measures it. Only looks while someone is looking at it.
final class EnergyMeter: ObservableObject {
    /// Percent of one processor core, and megabytes.
    @Published private(set) var processor: Double?
    @Published private(set) var memory: Double?
    /// The last minute, the newest last.
    @Published private(set) var lately: [Double] = []
    private(set) var isRunning = false
    private var timer: Timer?, last: (used: Double, at: Date)?
    /// Whether the page is still open, asked before every look.
    var isWatched: () -> Bool = { true }

    func start(every seconds: Double = 2) {
        guard !isRunning else { return }
        isRunning = true
        look()
        let t = Timer(timeInterval: seconds, repeats: true) { [weak self] _ in self?.look() }
        t.tolerance = seconds / 5
        RunLoop.main.add(t, forMode: .common)
        timer = t
    }

    func stop() { timer?.invalidate(); timer = nil; isRunning = false; last = nil; processor = nil; lately = [] }

    private func look() {
        guard isWatched() else { return stop() }
        guard let now = Self.usage() else { return }
        let at = Date()
        if let last, at > last.at {
            let new = (now.seconds - last.used) / at.timeIntervalSince(last.at) * 100
            processor = new; lately = (lately + [new]).suffix(30)
        }
        last = (now.seconds, at); memory = now.megabytes
    }

    static func usage() -> (seconds: Double, megabytes: Double)? {
        var info = rusage_info_v4(), base = mach_timebase_info_data_t()
        let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(getpid(), RUSAGE_INFO_V4, $0) } }
        guard ok == 0, mach_timebase_info(&base) == KERN_SUCCESS, base.denom > 0 else { return nil }
        let nanoseconds = Double(info.ri_user_time + info.ri_system_time) * Double(base.numer) / Double(base.denom)
        return (nanoseconds / 1e9, Double(info.ri_phys_footprint) / 1_048_576)
    }
}

/// The first page someone with a warm Mac should find.
struct EnergyPage: View {
    @ObservedObject var settings: Settings
    @ObservedObject var meter: EnergyMeter

    var body: some View {
        let scene = settings.scenery.scene(), list = DrawingCost.list(in: scene)
        Heading("How much it moves", "This makes the biggest difference.")
        HStack(spacing: 10) {
            way(.always, "play.fill", "Moves whenever you can see any of it.", 3)
            way(.whenFree, "moon.zzz.fill", "Keeps still after \(Int(Attention.patience)) seconds in another app.", 2)
            way(.never, "pause.fill", "Nothing moves unless you click it.", 1)
        }
        Heading("Kudzu right now", "Only the app itself, with this window. macOS does the drawing, and doesn't say how much of that is for Kudzu.").padding(.top, 6)
        HStack(spacing: 10) {
            Box {
                HStack {
                    figure(meter.processor.map { String(format: "%.1f%%", $0) }, "of one processor core")
                    Spacer()
                    Trace(values: meter.lately).stroke(Color.accentColor, style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                        .background(Trace(values: meter.lately, closed: true).fill(Color.accentColor.opacity(0.15))).frame(width: 230, height: 46)
                        .accessibilityHidden(true)
                }
            }
            Box { HStack { figure(meter.memory.map { String(format: "%.0f MB", $0) }, "of memory"); Spacer() } }.frame(width: 190)
        }
        Heading("What costs the most to draw", "Estimated from tests on another Mac. Together they cost less than the sum.").padding(.top, 6)
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 28), GridItem(.flexible())], spacing: 0) { ForEach(list, id: \.effect) { bar($0.effect, $0.cost) } }
    }

    private func figure(_ value: String?, _ what: String) -> some View {
        VStack(alignment: .leading, spacing: 1) { Text(value ?? "–").font(.system(size: 26, weight: .semibold)).monospacedDigit(); Text(what).font(.callout).foregroundStyle(.secondary) }
            .accessibilityElement(children: .combine)
    }

    private func way(_ m: Motion, _ symbol: String, _ note: String, _ cost: Int) -> some View {
        let on = settings.motion == m
        return Button { settings.motion = m } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 0) {
                    Image(systemName: symbol).font(.system(size: 16)).foregroundStyle(on ? Color.accentColor : .secondary)
                    Spacer()
                    ForEach(0..<3, id: \.self) { Image(systemName: "bolt.fill").font(.system(size: 10)).foregroundStyle(.primary.opacity($0 < cost ? 0.75 : 0.15)) }
                }
                .frame(height: 20)
                Text(m.title).fontWeight(.semibold)
                Text(note).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.leading).fixedSize(horizontal: false, vertical: true)
            }
            .padding(12).frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10).fill(on ? Color.accentColor.opacity(0.14) : .primary.opacity(0.05)))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(on ? Color.accentColor : .clear, lineWidth: 2)).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(m.title). \(note)").accessibilityAddTraits(on ? .isSelected : [])
    }

    private func bar(_ e: Effect, _ cost: DrawingCost) -> some View {
        let scene = settings.scenery.scene(), name = Self.name(e, scene), on = settings.switches.isOn(e), missing = settings.switches.missing(e)
        return HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 5) {
                HStack { Text(name).lineLimit(1); Spacer(); Text(cost.rawValue).font(.callout).foregroundStyle(.secondary) }
                GeometryReader { g in
                    Capsule().fill(.primary.opacity(0.08))
                    Capsule().fill(!on ? Color.secondary.opacity(0.35) : cost == .high ? .orange : .accentColor).frame(width: g.size.width * cost.part)
                }
                .frame(height: 5)
            }
            .accessibilityHidden(true)
            Toggle("\(name). Estimated cost: \(cost.rawValue)", isOn: Binding(get: { on }, set: { settings.switches[e] = $0 })).labelsHidden().toggleStyle(.switch).controlSize(.small).disabled(missing != nil)
        }
        .frame(height: 42).help(missing.map { Tile.hint($0, settings) } ?? "")
    }

    static func name(_ e: Effect, _ scene: Scene) -> String {
        switch e {
        case .land: return "Snow and leaves fall on windows"
        case .run: return "Animals run along windows"
        case .hop: return "Animals jump between windows"
        default: return e.name(in: scene) ?? ""
        }
    }
}

private extension DrawingCost {
    /// How long its bar is.
    var part: Double { [.low: 0.2, .medium: 0.6, .high: 1][self] ?? 0 }
}

/// A line through what was measured, the newest on the right.
private struct Trace: Shape {
    let values: [Double]
    var closed = false
    func path(in r: CGRect) -> Path {
        guard values.count > 1 else { return Path() }
        let most = max(1, values.max() ?? 1)
        func at(_ i: Int) -> CGPoint { CGPoint(x: r.maxX - r.width * Double(values.count - 1 - i) / 29, y: r.maxY - r.height * values[i] / most) }
        return Path { p in
            p.move(to: at(0)); for i in values.indices.dropFirst() { p.addLine(to: at(i)) }
            if closed { p.addLine(to: CGPoint(x: r.maxX, y: r.maxY)); p.addLine(to: CGPoint(x: at(0).x, y: r.maxY)); p.closeSubpath() }
        }
    }
}
