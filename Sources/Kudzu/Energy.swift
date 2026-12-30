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

    func stop() { timer?.invalidate(); timer = nil; isRunning = false; last = nil; processor = nil }

    private func look() {
        guard isWatched() else { return stop() }
        guard let now = Self.usage() else { return }
        let at = Date()
        if let last, at > last.at { processor = (now.seconds - last.used) / at.timeIntervalSince(last.at) * 100 }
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
    /// A switch from another page, with a cost beside it.
    let row: (Effect, String, DrawingCost) -> AnyView

    var body: some View {
        let scene = settings.scenery.scene()
        Section {
            Picker("Movement", selection: $settings.motion) { ForEach(Motion.allCases, id: \.self) { Text($0.title).tag($0) } }
                .pickerStyle(.radioGroup)
            Text(note).font(.callout).foregroundStyle(.secondary)
            LabeledContent("Save as much as possible") {
                Button("Save the Most Energy") { settings.motion = .never }.disabled(settings.motion == .never)
            }
        }
        Section {
            LabeledContent("Processor", value: meter.processor.map { String(format: "%.1f%% of one core", $0) } ?? "Measuring…")
            LabeledContent("Memory", value: meter.memory.map { String(format: "%.0f MB", $0) } ?? "Measuring…")
        } header: { Text("Kudzu itself, measured now") } footer: {
            Text("This window counts too. macOS does the drawing, and doesn't say how much of that is for Kudzu. That part is estimated below.").font(.callout).foregroundStyle(.secondary)
        }
        Section {
            ForEach(DrawingCost.list(in: scene), id: \.effect) { e, cost in row(e, Self.name(e, scene), cost) }
        } header: { Text("Drawing while it moves, estimated") } footer: {
            Text("From tests on another Mac, each one moving by itself. Together they cost less than the sum. Animals on windows pass too rarely to test, so theirs is a guess.").font(.callout).foregroundStyle(.secondary)
        }
    }

    private var note: String {
        switch settings.motion {
        case .always: return "Moves whenever any of it can be seen."
        case .whenFree: return "Keeps still after \(Int(Attention.patience)) seconds in another app. Moves again when you go back to the desktop or point at the ground."
        case .never: return "Nothing moves by itself. It still answers when you click."
        }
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
