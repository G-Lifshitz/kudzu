// Measures what each scenery costs, including what macOS (WindowServer) spends drawing it.
// Run by measure.sh on a GitHub Mac. Never on yours: it opens and closes the app over and over.
//
// Every scenery is compared with the same Mac without Kudzu just before and just after it,
// and all of them come round several times in a new order, so a Mac that slows down or gets
// busy shows up as spread instead of as a cost.
import AppKit
import IOKit

let env = ProcessInfo.processInfo.environment
guard env["RUNNER_ENVIRONMENT"] == "github-hosted" else { print("Only on a GitHub Mac."); exit(1) }

let out = URL(fileURLWithPath: CommandLine.arguments[1])
let rounds = Int(env["ROUNDS"] ?? "") ?? 3, seconds = Double(env["SECONDS_EACH"] ?? "") ?? 30, warmUp = 12.0
func wait(_ s: Double) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }

// MARK: What to compare

struct Case: Hashable {
    let scenery: String   // the saved name
    /// How the desktop is. After an @ comes how many times a second slow things are redrawn (0 is up to macOS),
    /// "-main" is the app as it is on the main branch, and "only-" leaves nothing moving but one feature.
    let kind: String
    var way: String { String(kind.prefix { $0 != "@" && $0 != "+" }).replacingOccurrences(of: "-main", with: "") }
    /// After a + comes a way of drawing to try out.
    var attempt: String? { kind.contains("+") ? String(kind.drop { $0 != "+" }.dropFirst()) : nil }
    var isMain: Bool { kind.hasSuffix("-main") }
    var only: String? { kind.hasPrefix("only-") ? String(kind.dropFirst(5)) : nil }
    var redraws: String? { kind.contains("@") ? String(kind.drop { $0 != "@" }.dropFirst()) : nil }
    var name: String { "\(scenery), \(kind)" }
}
let sceneries = (env["SCENERIES"] ?? "jungle,forest,desert,ocean,snow,spring,summer,autumn").split(separator: ",").map(String.init)
let wanted = (env["KINDS"] ?? "day,windows,night").split(separator: ",").map(String.init)
var cases = wanted.flatMap { k in sceneries.map { Case(scenery: $0, kind: k) } }
// The same scenery keeping still, and with a window over the desktop.
cases += (env["EXTRA"] ?? "jungle:still,snow:maximised,snow:covered").split(separator: ",").map { let p = $0.split(separator: ":"); return Case(scenery: String(p[0]), kind: String(p[1])) }

let windowEffects = ["settle", "land", "run", "hop"]
/// Everything that moves by itself, and what only comes out at night.
let restless = ["drift", "butterflies", "fish", "roller", "residents", "fireflies", "owl", "glow", "sleeper"] + windowEffects
let nightly = ["fireflies", "owl", "glow", "sleeper", "moon", "darkness"]
func arguments(_ c: Case) -> [String] {
    // A test Mac always seems busy, and then the scenery calms down. The others come and go by chance.
    var off = ["heat", "disk", "webs", "party", "finds"]
    if let only = c.only { off += restless.filter { $0 != only } } else if !["windows", "work"].contains(c.way) { off += windowEffects }
    let night = c.way == "night" || c.only.map(nightly.contains) ?? false
    let options: [String: String] = [
        "scenery": c.scenery, "light": night ? "night" : "day", "thirsty": c.way == "still" ? "YES" : "NO",
        "motion": c.way == "work" ? "whenFree" : "always", "patience": "2",
        "effectsOff": "(" + off.joined(separator: ",") + ")", "pretendOld": "YES", "squirrelSeconds": "100000", "settleSeconds": "2"]
    var list = ["--debug"]
    for (key, value) in options { list += ["-" + key, value] }
    if let redraws = c.redraws { list += ["-redraws", redraws] }
    if let attempt = c.attempt { list += ["-attempt", attempt] }
    return list
}

// MARK: The clock of every process

@discardableResult func run(_ tool: String, _ a: [String]) -> String {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: tool); p.arguments = a; p.standardOutput = pipe; p.standardError = pipe
    try? p.run(); let d = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    return String(decoding: d, as: UTF8.self)
}
/// Seconds of processor time so far, by the name of the program.
func used() -> [String: Double] {
    var all: [String: Double] = [:]
    for line in run("/bin/ps", ["-axo", "time=,comm="]).split(separator: "\n") {
        let p = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
        guard p.count == 2 else { continue }
        let t = p[0].split(separator: ":").reduce(0.0) { $0 * 60 + (Double($1) ?? 0) }
        all[(String(p[1]) as NSString).lastPathComponent, default: 0] += t
    }
    return all
}
/// Seconds all processors together have been busy.
func machine() -> Double {
    var load = host_cpu_load_info(), n = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
    _ = withUnsafeMutablePointer(to: &load) { $0.withMemoryRebound(to: integer_t.self, capacity: Int(n)) { host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &n) } }
    return (Double(load.cpu_ticks.0) + Double(load.cpu_ticks.1) + Double(load.cpu_ticks.3)) / 100
}
/// Seconds of graphics time so far, by the name of the program. Empty where macOS doesn't say.
func drawn() -> [String: Double] {
    var all: [String: Double] = [:], cards: io_iterator_t = 0
    guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &cards) == KERN_SUCCESS else { return [:] }
    while case let card = IOIteratorNext(cards), card != 0 {
        var clients: io_iterator_t = 0
        IORegistryEntryGetChildIterator(card, kIOServicePlane, &clients)
        while case let client = IOIteratorNext(clients), client != 0 {
            func get(_ key: String) -> Any? { IORegistryEntryCreateCFProperty(client, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() }
            // "pid 417, WindowServer"
            if let who = (get("IOUserClientCreator") as? String)?.components(separatedBy: ", ").last, let use = get("AppUsage") as? [[String: Any]] {
                all[who, default: 0] += use.reduce(0) { $0 + (($1["accumulatedGPUTime"] as? NSNumber)?.doubleValue ?? 0) } / 1e9
            }
            IOObjectRelease(client)
        }
        IOObjectRelease(clients); IOObjectRelease(card)
    }
    IOObjectRelease(cards)
    return all
}
func memory(_ pid: pid_t) -> Double {
    var info = rusage_info_v4()
    let ok = withUnsafeMutablePointer(to: &info) { $0.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) { proc_pid_rusage(pid, RUSAGE_INFO_V4, $0) } }
    return ok == 0 ? Double(info.ri_phys_footprint) / 1_048_576 : 0
}

// MARK: The desktop

let id = "app.desktopjungle.DesktopJungle", log = out.appendingPathComponent("kudzu.log")
func kudzu() -> [NSRunningApplication] { NSRunningApplication.runningApplications(withBundleIdentifier: id) }
func quit() {
    kudzu().forEach { $0.forceTerminate() }
    while !kudzu().isEmpty { wait(0.2) }
}
let app = NSApplication.shared
app.setActivationPolicy(.regular)   // an app someone works in
app.finishLaunching()
let screen = NSScreen.screens[0], whole = screen.frame, free = screen.visibleFrame
func window(_ f: CGRect, _ style: NSWindow.StyleMask = [.titled]) -> NSWindow {
    let w = NSWindow(contentRect: f, styleMask: style, backing: .buffered, defer: false)
    w.isReleasedWhenClosed = false; w.title = "Still"; w.animationBehavior = .none
    return w
}
// Two windows that never change, open all the time. Something can settle on them, and most of the desktop shows.
let still = [window(CGRect(x: whole.width * 0.1, y: whole.height * 0.4, width: whole.width * 0.3, height: whole.height * 0.25)),
             window(CGRect(x: whole.width * 0.46, y: whole.height * 0.5, width: whole.width * 0.3, height: whole.height * 0.25))]
still.forEach { $0.orderFrontRegardless() }
let maximised = window(free), covering = window(whole, [.borderless])
maximised.setFrame(free, display: false)
covering.level = .statusBar + 1
covering.backgroundColor = .gray
let full = window(free, [.titled, .resizable])
full.collectionBehavior = .fullScreenPrimary

// MARK: Measuring

struct Sample { let round: Int, what: Case?, moving: String, server, gpu, app, finder, all, memory: Double }
var samples: [Sample] = []
let csv = out.appendingPathComponent("samples.csv")
func save(_ s: String) {
    if let h = FileHandle(forWritingAtPath: csv.path) { h.seekToEndOfFile(); h.write(Data(s.utf8)); try? h.close() } else { try? Data(s.utf8).write(to: csv) }
}
save("time,round,scenery,kind,moving,WindowServer %,WindowServer GPU %,Kudzu %,Finder %,whole Mac %,Kudzu MB\n")

/// Once WindowServer needed five times as much for the same pictures, for every scenery from then on.
/// This writes down what it's doing, once while it's cheap and once while it's dear.
var seen: Set<String> = []
func lookInside(_ s: Sample) {
    let how = s.server > 40 ? "dear" : "cheap"
    guard s.moving == "true", seen.insert(how).inserted else { return }
    run("/usr/bin/sudo", ["/usr/bin/sample", "WindowServer", "3", "-file", out.appendingPathComponent("WindowServer \(how).txt").path])
}

func launch(_ c: Case) {
    try? FileManager.default.removeItem(at: log)
    run("/usr/bin/open", ["-n", "-g", "--stdout", log.path, c.isMain ? "/Applications/Before/Kudzu.app" : "/Applications/Kudzu.app", "--args"] + arguments(c))
}
func photograph(_ c: Case) {
    launch(c); wait(warmUp)
    run("/usr/sbin/screencapture", ["-x", out.appendingPathComponent("\(c.name).png").path])
    quit()
}

func measure(_ c: Case?, round: Int) {
    if c?.way == "maximised" { maximised.orderFrontRegardless() }
    if c?.way == "covered" { covering.orderFrontRegardless() }
    if c?.way == "fullscreen" { full.makeKeyAndOrderFront(nil); full.toggleFullScreen(nil); wait(3) }
    app.activate(ignoringOtherApps: true)
    if let c { launch(c) }
    wait(warmUp)
    let from = Date(), a = used(), g = drawn(), m = machine()
    wait(seconds)
    let b = used(), h = drawn(), n = machine(), long = Date().timeIntervalSince(from)
    func percent(_ name: String) -> Double { ((b[name] ?? 0) - (a[name] ?? 0)) / long * 100 }
    let said = (try? String(contentsOf: log, encoding: .utf8)) ?? ""
    let moving = c == nil ? "-" : said.components(separatedBy: "moving: [").last.map { String($0.prefix { $0 != "]" }) } ?? "?"
    let resting = said.components(separatedBy: "resting: ").last?.hasPrefix("true") ?? false
    let s = Sample(round: round, what: c, moving: said.contains("moving: [") || c == nil ? moving + (resting ? " but resting" : "") : "?", server: percent("WindowServer"), gpu: ((h["WindowServer"] ?? 0) - (g["WindowServer"] ?? 0)) / long * 100, app: percent("Kudzu"), finder: percent("Finder"),
                   all: (n - m) / long * 100, memory: kudzu().first.map { memory($0.processIdentifier) } ?? 0)
    samples.append(s)
    let line = "\(ISO8601DateFormatter().string(from: from)),\(round),\(c?.scenery ?? "none"),\(c?.kind ?? "none"),\(s.moving)," + [s.server, s.gpu, s.app, s.finder, s.all, s.memory].map { String(format: "%.2f", $0) }.joined(separator: ",") + "\n"
    save(line); print(line, terminator: ""); fflush(stdout)
    lookInside(s)
    if c?.way == "fullscreen" { full.toggleFullScreen(nil); wait(3); full.orderOut(nil) }
    quit(); maximised.orderOut(nil); covering.orderOut(nil)
}

quit()
for round in 1...rounds {
    for (i, c) in cases.shuffled().enumerated() {
        if i % 3 == 0 { measure(nil, round: round) }
        measure(c, round: round)
    }
}
measure(nil, round: rounds)
// Pictures come last, so that taking them changes nothing.
for c in [Case(scenery: "snow", kind: "day"), Case(scenery: "snow", kind: "windows"), Case(scenery: "forest", kind: "night"), Case(scenery: "snow", kind: "work")] { photograph(c) }

// MARK: What came of it

/// What a sample adds to the Mac without Kudzu, going by the nearest time before and after it.
func extra(_ i: Int, _ value: (Sample) -> Double) -> Double? {
    guard let before = samples[..<i].last(where: { $0.what == nil }), let after = samples[(i + 1)...].first(where: { $0.what == nil }) else { return nil }
    return value(samples[i]) - (value(before) + value(after)) / 2
}
func spread(_ list: [Double]) -> String {
    let s = list.sorted()
    guard !s.isEmpty else { return "?" }
    let middle = s.count % 2 == 1 ? s[s.count / 2] : (s[s.count / 2 - 1] + s[s.count / 2]) / 2
    return String(format: "%.1f (%.1f to %.1f)", middle, s[0], s[s.count - 1])
}
func row(_ name: String, _ of: [Int]) -> String {
    let own = of.map { samples[$0].app }
    return "| \(name) | \(spread(of.compactMap { extra($0) { $0.server } })) | \(spread(of.compactMap { extra($0) { $0.gpu } })) | \(spread(own)) | \(spread(of.compactMap { extra($0) { $0.all } })) | \(spread(of.map { samples[$0].memory })) | \(Set(of.map { samples[$0].moving }).sorted().joined(separator: "/")) |"
}
let bare = samples.indices.filter { samples[$0].what == nil }
var table = "Percent of one processor on top of the same Mac without Kudzu: the middle of \(rounds) rounds of \(Int(seconds)) s, and the lowest and highest.\n\n"
table += "Without Kudzu WindowServer uses \(spread(bare.map { samples[$0].server })), the whole Mac \(spread(bare.map { samples[$0].all })). Display \(Int(whole.width))x\(Int(whole.height)) at \(screen.backingScaleFactor)x, \(screen.maximumFramesPerSecond) frames a second.\n\n"
table += "| | WindowServer | WindowServer, graphics | Kudzu itself | Whole Mac | Kudzu's memory, MB | Moving |\n|---|---|---|---|---|---|---|\n"
// The first row is what no difference looks like: the Mac without Kudzu, compared in the same way.
table += row("nothing", bare) + "\n"
for c in cases { table += row(c.name, samples.indices.filter { samples[$0].what == c }) + "\n" }
try? table.write(to: out.appendingPathComponent("results.md"), atomically: true, encoding: .utf8)
if let s = env["GITHUB_STEP_SUMMARY"], let h = FileHandle(forWritingAtPath: s) { h.seekToEndOfFile(); h.write(Data(table.utf8)) }
print("Graphics time so far, by program:", drawn())
print(table)
