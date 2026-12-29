// Uses Kudzu the way a person would, with a real mouse, and checks what came of it.
// Run by hands-on.sh on a GitHub Mac. Never on yours: it takes over the screen.
import AppKit

guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else { print("Only on a GitHub Mac."); exit(1) }

let out = URL(fileURLWithPath: CommandLine.arguments[1]), home = FileManager.default.homeDirectoryForCurrentUser
let desktop = home.appendingPathComponent("Desktop"), files = FileManager.default
let screen = CGDisplayBounds(CGMainDisplayID())
func wait(_ s: Double) { RunLoop.current.run(until: Date().addingTimeInterval(s)) }
func until(_ most: Double, _ done: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(most)
    while Date() < end { if done() { return true }; wait(0.25) }
    return done()
}

// MARK: Hands

let source = CGEventSource(stateID: .hidSystemState)
var at = CGPoint(x: screen.midX, y: screen.midY)
func post(_ t: CGEventType, _ p: CGPoint, _ b: CGMouseButton = .left, clicks: Int64 = 1) {
    let e = CGEvent(mouseEventSource: source, mouseType: t, mouseCursorPosition: p, mouseButton: b)!
    if t != .mouseMoved { e.setIntegerValueField(.mouseEventClickState, value: clicks) }
    e.flags = []   // or a shortcut's Command would still be held down
    e.post(tap: .cghidEventTap); at = p
}
func glide(to p: CGPoint, _ t: CGEventType = .mouseMoved, steps: Int = 30) {
    let from = at
    for i in 1...steps { let q = Double(i) / Double(steps); post(t, CGPoint(x: from.x + (p.x - from.x) * q, y: from.y + (p.y - from.y) * q)); wait(0.015) }
}
func click(_ p: CGPoint, _ b: CGMouseButton = .left, times: Int = 1) {
    glide(to: p); wait(0.4)
    for n in 1...times {
        post(b == .left ? .leftMouseDown : .rightMouseDown, p, b, clicks: Int64(n)); wait(0.06)
        post(b == .left ? .leftMouseUp : .rightMouseUp, p, b, clicks: Int64(n)); wait(0.08)
    }
}
/// False if what was to be dragged had gone before it was held.
@discardableResult func drag(_ a: CGPoint, to b: CGPoint, still there: () -> Bool = { true }) -> Bool {
    glide(to: a); wait(0.4)
    guard there() else { return false }
    post(.leftMouseDown, a); wait(0.35)
    glide(to: b, .leftMouseDragged, steps: 60); wait(0.8)
    post(.leftMouseUp, b)
    return true
}
func key(_ code: CGKeyCode, _ flags: CGEventFlags = []) {
    for down in [true, false] { let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)!; e.flags = flags; e.post(tap: .cghidEventTap); wait(0.05) }
}
func type(_ s: String) {
    for c in s { for down in [true, false] { let e = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: down)!; let u = Array(String(c).utf16); e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u); e.post(tap: .cghidEventTap) }; wait(0.04) }
}

// MARK: Eyes

@discardableResult func run(_ tool: String, _ a: [String]) -> String {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: tool); p.arguments = a; p.standardOutput = pipe; p.standardError = pipe
    try? p.run(); let d = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    return String(decoding: d, as: UTF8.self)
}
var pictures = 0
func look(_ name: String) { pictures += 1; run("/usr/sbin/screencapture", ["-x", "-C", out.appendingPathComponent(String(format: "%02d %@.png", pictures, name)).path]) }
@discardableResult func script(_ s: String) -> String { run("/usr/bin/osascript", ["-e", s]).trimmingCharacters(in: .whitespacesAndNewlines) }

func log() -> String { (try? String(contentsOf: out.appendingPathComponent("kudzu.log"), encoding: .utf8)) ?? "" }
func presses(_ what: String) -> Int { log().components(separatedBy: "Pressed: \(what)").count - 1 }
/// Changing the folder makes the app look again and say what it sees.
func nudge() { let f = desktop.appendingPathComponent(".nudge"); try? Data().write(to: f); wait(1); try? files.removeItem(at: f); wait(1.8) }
func standing(_ what: String) -> [CGPoint] {
    nudge()
    guard let line = log().components(separatedBy: "\n").last(where: { $0.hasPrefix("Standing: ") }) else { return [] }
    return line.dropFirst(10).components(separatedBy: ", ").compactMap { s in
        let p = s.split(separator: " "); return p.count == 3 && p[0] == what ? CGPoint(x: Double(p[1])!, y: Double(p[2])!) : nil
    }
}

func get(_ e: AXUIElement, _ a: String) -> AnyObject? { var v: AnyObject?; AXUIElementCopyAttributeValue(e, a as CFString, &v); return v }
func frame(_ e: AXUIElement) -> CGRect {
    var p = CGPoint.zero, s = CGSize.zero
    if let v = get(e, "AXPosition") { AXValueGetValue(v as! AXValue, .cgPoint, &p) }
    if let v = get(e, "AXSize") { AXValueGetValue(v as! AXValue, .cgSize, &s) }
    return CGRect(origin: p, size: s)
}
func app(_ id: String) -> AXUIElement? { NSRunningApplication.runningApplications(withBundleIdentifier: id).first.map { AXUIElementCreateApplication($0.processIdentifier) } }
func find(_ e: AXUIElement, depth: Int = 12, _ ok: (AXUIElement) -> Bool) -> AXUIElement? {
    if ok(e) { return e }
    guard depth > 0 else { return nil }
    for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { if let hit = find(c, depth: depth - 1, ok) { return hit } }
    return nil
}
func called(_ name: String) -> (AXUIElement) -> Bool {
    { e in ["AXTitle", "AXFilename", "AXValue", "AXDescription"].contains { a in (get(e, a) as? String).map { $0 == name || $0 == (name as NSString).deletingPathExtension } ?? false } }
}
let kudzu = "app.desktopjungle.DesktopJungle", finder = "com.apple.finder"

/// Where the app thinks an icon is, which is also a check that it found it.
func icon(_ name: String) -> CGPoint? {
    nudge()
    for line in log().components(separatedBy: "\n").reversed() where line.contains(" \(name): (") {
        let n = line.components(separatedBy: "\(name): (")[1].components(separatedBy: CharacterSet(charactersIn: "(), ")).compactMap(Double.init)
        if n.count >= 4 { return CGPoint(x: n[0] + n[2] / 2, y: n[1] + n[3] / 2) }
    }
    return nil
}
func windows(of owner: String) -> [CGRect] {
    (CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? [])
        .filter { $0[kCGWindowOwnerName as String] as? String == owner && $0[kCGWindowLayer as String] as? Int == 0 }
        .compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
}
func exists(_ name: String) -> Bool { files.fileExists(atPath: desktop.appendingPathComponent(name).path) }

/// A busy Mac can miss the last bit of a move, and a menu then waits for the next. A hand is never quite still.
func fidget() { post(.mouseMoved, CGPoint(x: at.x + 2, y: at.y)); wait(0.05); post(.mouseMoved, CGPoint(x: at.x - 2, y: at.y)) }

/// How much of an icon at `p` is as pale as a sheet of paper is, even at night.
func paper(at p: CGPoint) -> Double {
    let shot = out.appendingPathComponent("paper.png"); defer { try? files.removeItem(at: shot) }
    run("/usr/sbin/screencapture", ["-x", "-R\(Int(p.x) - 20),\(Int(p.y) - 26),40,52", shot.path])
    guard let d = try? Data(contentsOf: shot), let b = NSBitmapImageRep(data: d) else { return 0 }
    var pale = 0, all = 0
    for x in stride(from: 0, to: b.pixelsWide, by: 2) {
        for y in stride(from: 0, to: b.pixelsHigh, by: 2) {
            guard let c = b.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
            let low = min(c.redComponent, c.greenComponent, c.blueComponent), high = max(c.redComponent, c.greenComponent, c.blueComponent)
            all += 1; if low > 0.4, high - low < 0.2 { pale += 1 }
        }
    }
    return all == 0 ? 0 : Double(pale) / Double(all)
}

/// Chooses from the app's menu bar menu.
func choose(_ path: [String]) -> Bool {
    guard let k = app(kudzu), let bar = get(k, "AXExtrasMenuBar"), let top = (get(bar as! AXUIElement, "AXChildren") as? [AXUIElement])?.first else { return false }
    let f = frame(top); click(CGPoint(x: f.midX, y: f.midY)); wait(1)
    var here = top
    for (i, name) in path.enumerated() {
        guard let e = find(here, depth: 3, { get($0, "AXTitle") as? String == name && get($0, "AXRole") as? String == "AXMenuItem" }), until(6, { if frame(e).width > 20 { return true }; fidget(); return false }) else { look("menu without \(name)"); key(53); key(53); return false }
        // Sideways into a submenu first, or it closes on the way.
        let f = frame(e), x = f.minX + 30
        if i > 0 { glide(to: CGPoint(x: x, y: at.y)) }
        glide(to: CGPoint(x: x, y: f.midY)); wait(1)
        if i == path.count - 1 { look("menu"); click(CGPoint(x: x, y: f.midY)) }
        here = e
    }
    wait(0.8)
    return true
}

// MARK: Results

var results: [(String, String, String)] = []
let began = Date()
func note(_ what: String, _ ok: Bool?, _ why: String = "") {
    let mark = ok.map { $0 ? "pass" : "FAIL" } ?? "not tried"
    results.append((mark, what, why)); print("[\(mark)] \(Int(Date().timeIntervalSince(began)))s \(what) \(why)"); fflush(stdout)
}

/// Not under the Dock, which is in the middle.
let ground = CGPoint(x: 90, y: screen.maxY - 34), low = screen.maxY - 120
print("Display \(screen), Accessibility \(AXIsProcessTrusted()), Reduce Motion \(NSWorkspace.shared.accessibilityDisplayShouldReduceMotion)")
print(run("/bin/launchctl", ["managername"]))

// A few old files and one near the bottom of the screen.
func put(_ name: String, days: Double, at p: CGPoint) {
    let u = desktop.appendingPathComponent(name)
    try? Data("hello".utf8).write(to: u); wait(0.5)
    let said = script("tell application \"Finder\" to set desktop position of item \"\(name)\" of desktop to {\(Int(p.x)), \(Int(p.y))}")
    if !said.isEmpty { print("Finder: \(said)") }
    let date = Date().addingTimeInterval(-days * 86_400 - 60)
    try? files.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: u.path)
    var list = attrlist(); list.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT); list.commonattr = attrgroup_t(ATTR_CMN_ADDEDTIME)
    var time = timespec(tv_sec: Int(date.timeIntervalSince1970), tv_nsec: 0)
    setattrlist(u.path, &list, &time, MemoryLayout<timespec>.size, 0)
}
look("before")
put("low.txt", days: 200, at: CGPoint(x: 300, y: low))
put("old.txt", days: 90, at: CGPoint(x: 300, y: 200))
wait(4); look("files")

// 1. A file near the bottom.
if let p = icon("low.txt") {
    click(p, times: 2)
    note("Open a file near the bottom", until(20) { !windows(of: "TextEdit").isEmpty }, "icon at \(p)")
    look("opened low file")
} else { note("Open a file near the bottom", false, "the app doesn't know where it is") }
run("/usr/bin/killall", ["TextEdit"]); wait(1)
let left = standing("relic"); look("what it left")
if let p = left.first {
    let had = presses("relic"); click(CGPoint(x: p.x, y: p.y + 20)); _ = until(5) { presses("relic") > had }; look("relic clicked")
    note("The old file leaves something, and clicking it works", left.count == 1 && presses("relic") > had, "\(left)")
} else { note("The old file leaves something, and clicking it works", false, "nothing there") }

// 2. A disk near the bottom.
run("/usr/bin/hdiutil", ["create", "-size", "10m", "-fs", "HFS+", "-volname", "Spare", "/tmp/spare.dmg"])
run("/usr/bin/hdiutil", ["attach", "/tmp/spare.dmg"]); wait(3)
script("tell application \"Finder\" to close windows")
print("Disk:", script("tell application \"Finder\" to set desktop position of disk \"Spare\" to {460, \(Int(low))}")); wait(3)
if let p = icon("Spare") {
    click(p, times: 2)
    note("Open a disk near the bottom", until(10) { !windows(of: "Finder").isEmpty }, "icon at \(p)")
    look("opened disk")
} else { note("Open a disk near the bottom", false, "the app doesn't know where it is") }
script("tell application \"Finder\" to close windows"); wait(1)

// 3. From a Finder window over the ground, dropped on the ground and higher up.
let bag = home.appendingPathComponent("Bag"); try? files.createDirectory(at: bag, withIntermediateDirectories: true)
for (name, drop) in [("to the ground.txt", ground), ("to the middle.txt", CGPoint(x: 150, y: 420))] {
    try? Data("x".utf8).write(to: bag.appendingPathComponent(name))
    script("""
    tell application "Finder"
      activate
      open (POSIX file "\(bag.path)" as alias)
      set current view of front Finder window to icon view
      set bounds of front Finder window to {520, \(Int(screen.maxY) - 330), 960, \(Int(screen.maxY) - 5)}
    end tell
    """)
    wait(2.5)
    let win = app(finder).flatMap { get($0, "AXFocusedWindow") }
    if let win, let item = find(win as! AXUIElement, called(name)) {
        let f = frame(item)
        drag(CGPoint(x: f.midX, y: f.minY + min(30, f.height / 2)), to: drop)
        note("Drag \(name.dropLast(4)) from a window over the ground", until(6) { exists(name) }, "\(f) to \(drop)")
    } else { note("Drag \(name.dropLast(4)) from a window over the ground", false, "couldn't find the file in the window") }
    look("dragged \(name.dropLast(4))")
    script("tell application \"Finder\" to close windows"); wait(1)
    // It's no use there if nobody can see it.
    if exists(name), let p = icon(name) {
        glide(to: CGPoint(x: screen.midX, y: 300)); wait(0.5)
        let seen = paper(at: p); look("\(name.dropLast(4)) seen")
        note("The file dropped \(name.dropLast(4)) can be seen", seen > 0.4, String(format: "%.0f%% of it, icon at ", seen * 100) + "\(p)")
    } else { note("The file dropped \(name.dropLast(4)) can be seen", false, "the app doesn't know where it is") }
}
for n in ["to the ground.txt"] { try? files.removeItem(at: desktop.appendingPathComponent(n)) }

// 4. A screenshot's thumbnail. It leaves by itself after a few seconds, so no picture of it is taken first.
func thumbnail() -> CGRect? {
    (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? [])
        .filter { ($0[kCGWindowOwnerName as String] as? String ?? "").lowercased().hasPrefix("screen") }   // "Screenshot", or "screencaptureui"
        .compactMap { ($0[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
        .first { $0.width > 60 && $0.width < 500 && $0.midX > screen.midX }
}
let before = Set((try? files.contentsOfDirectory(atPath: desktop.path)) ?? [])
var held = false, tries = 0, thumb: CGRect?
// Only one that had gone before the mouse got there is tried again, never a drag that failed.
while !held, tries < 3 {
    tries += 1; glide(to: CGPoint(x: screen.maxX - 90, y: screen.maxY - 200)); key(20, [.maskCommand, .maskShift])
    guard until(8, { thumbnail() != nil }) else { continue }
    wait(0.8); thumb = thumbnail()
    if let t = thumb { held = drag(CGPoint(x: t.midX, y: t.midY), to: CGPoint(x: 150, y: 560), still: { thumbnail() != nil }) }
    if !held { wait(6) }
}
let landed = held && until(8) { !Set((try? files.contentsOfDirectory(atPath: desktop.path)) ?? []).subtracting(before).filter { $0.hasSuffix(".png") }.isEmpty }
let shots = run("/bin/ls", [home.appendingPathComponent("Pictures/Shots").path])
note("Drag a screenshot's thumbnail", landed, "try \(tries), at \(thumb.map { "\($0)" } ?? "nowhere")" + (landed ? "" : ", held \(held), in the screenshots folder: \(shots)")); look("after thumbnail")
if !held { look("no thumbnail"); print("On screen:", Set((CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { $0[kCGWindowOwnerName as String] as? String })) }

// 5. Out of a Dock stack.
if let dock = app("com.apple.dock"), let tile = find(dock, called("Stacked")) {
    let f = frame(tile); click(CGPoint(x: f.midX, y: f.midY)); wait(2); look("dock stack")
    if let item = find(dock, called("from the dock.txt")) {
        let g = frame(item)
        drag(CGPoint(x: g.midX, y: g.midY), to: CGPoint(x: 150, y: 300))
        note("Drag a file out of a Dock stack", until(6) { exists("from the dock.txt") }, "\(g)")
    } else { note("Drag a file out of a Dock stack", false, "couldn't find the file in the stack") }
    key(53); wait(1)
} else { note("Drag a file out of a Dock stack", nil, "no stack in the Dock") }
look("after dock stack")

// 6. Plant and pick.
click(ground); wait(2)
var plants = standing("plant"); look("planted")
note("Click the ground to plant", plants.count == 1, "\(plants)")
click(CGPoint(x: ground.x, y: ground.y - 4)); wait(2)
plants = standing("plant"); look("picked")
note("Click the plant to pick it", plants.isEmpty && presses("sprout") > 0, "\(plants)")

// 7. The ground's own menu.
for x in [60.0, 130, 200] { click(CGPoint(x: x, y: ground.y)); wait(1) }
let planted = standing("plant").count
func pick(_ words: String) { click(CGPoint(x: 200, y: screen.maxY - 14), .right); wait(1); look("right-click"); type(words); wait(0.5); key(36); wait(1.5) }
pick("Remove All"); let removed = standing("plant").count; look("removed")
note("Right-click: remove all plants", planted == 3 && removed == 0, "\(planted) then \(removed)")
pick("Put Plants"); let back = standing("plant").count; look("put back")
note("Right-click: put plants back", back == planted && back > 0, "\(back)")
// It's evening on some of these Macs, and the animals are asleep.
if let p = standing("sleeper").first {
    let had = presses("sleeper"); click(p); wait(1); look("woken")
    note("Wake the sleeping animal", presses("sleeper") > had, "\(p)")
} else { note("Wake the sleeping animal", nil, "it isn't night") }
let sunny = choose(["Preview", "Time of Day", "Day"]) && until(6) { nudge(); return (log().components(separatedBy: "\n").last { $0.hasPrefix("Scenery: ") } ?? "").contains("light: Kudzu.World.Light.day") }
look("day"); note("Preview > Time of Day > Day", sunny)
let lines = log().count
pick("Feed"); look("fed"); nudge(); look("eating")
note("Right-click: feed", log().dropFirst(lines).contains("food "), "")

// 8 and 9. An animal, and a rare find.
func tap(_ what: String, _ named: String) -> (Bool, String) {
    let had = presses(named); var where_: [CGPoint] = []
    for _ in 0..<6 {
        where_ = standing(what)
        for p in where_ { click(p); wait(0.4); if presses(named) > had { return (true, "\(p)") } }
    }
    return (false, "\(where_)")
}
let animal = tap("animal", "resident"); look("animal")
note("Click an animal", animal.0, animal.1)
let offered = choose(["Preview", "Rare Find"]); wait(1); look("rare find")
let found = tap("find", "find"); look("rare find clicked")
note("Preview > Rare Find, then click it", offered && found.0, "menu \(offered), \(found.1)")

// The sceneries that play by themselves. Everything they do is watched, and what it costs.
func used() -> Double {   // seconds of processor time so far
    let t = run("/bin/ps", ["-axo", "time,comm"]).components(separatedBy: "\n").first { $0.hasSuffix("MacOS/Kudzu") } ?? ""
    return t.split(separator: " ").first.map { $0.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) } } ?? 0
}
// The games need clear ground to happen on, and these screens are small.
script("tell application \"Finder\" to set desktop position of item \"low.txt\" of desktop to {300, 330}"); wait(2)
var busiest = 0.0
for name in ["Bomb Site", "Blocks", "Zombie Lawn"] {
    guard choose(["Scenery", name]) else { note("\(name) in the real app", false, "not in the menu"); continue }
    wait(4); script("tell application \"Finder\" to close windows"); look(name)
    let from = used()
    for i in 1...4 { wait(6); look("\(name) \(i)") }
    let percent = (used() - from) / 24 * 100, players = standing("game"), had = presses("game")
    busiest = max(busiest, percent)
    if let p = players.first { click(p); _ = until(4) { presses("game") > had }; look("\(name) clicked") }
    note("\(name) in the real app", !players.isEmpty && presses("game") > had, String(format: "%.1f%% of a processor, ", percent) + "\(players)")
}
_ = choose(["Scenery", "Jungle"]); wait(2)
let pid = NSRunningApplication.runningApplications(withBundleIdentifier: kudzu).first?.processIdentifier ?? 0
// What Activity Monitor calls Memory.
let memory = run("/usr/bin/top", ["-l", "1", "-pid", "\(pid)", "-stats", "mem"]).split(separator: "\n").last.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
let megabytes = memory.hasSuffix("K") ? 1 : memory.hasSuffix("M") || memory.hasSuffix("M+") || memory.hasSuffix("M-") ? Double(memory.prefix { $0.isNumber }) ?? 999 : 999
note("Under 1% of a processor and 100 MB", busiest < 1 && megabytes < 100, String(format: "%.1f%% at most in a game, ", busiest) + memory)

// 10. A window as large as it gets.
try? Data("x".utf8).write(to: bag.appendingPathComponent("large.txt"))
run("/usr/bin/open", ["-a", "TextEdit", bag.appendingPathComponent("large.txt").path]); wait(4)
if let w = app("com.apple.TextEdit").flatMap({ get($0, "AXFocusedWindow") }) {
    let e = w as! AXUIElement
    var p = CGPoint.zero, z = screen.size
    AXUIElementSetAttributeValue(e, "AXPosition" as CFString, AXValueCreate(.cgPoint, &p)!)
    AXUIElementSetAttributeValue(e, "AXSize" as CFString, AXValueCreate(.cgSize, &z)!)
    wait(6); print("Window:", frame(e))
}
look("maximised")
let bar = NSScreen.main.map { $0.frame.maxY - $0.visibleFrame.maxY } ?? 24
let covering = (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).filter { $0[kCGWindowOwnerName as String] as? String == "Kudzu" }
    .compactMap { w in (w[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) }.map { ($0, w[kCGWindowLayer as String] as? Int ?? 0) } }
print("Kudzu's windows:", covering)
note("A maximised window leaves the menu bar clear", !covering.contains { $0.1 > 0 && $0.1 != 25 && $0.0.minY < bar - 1 && $0.0.width > 200 }, "menu bar \(bar)")

// 11. The screen goes dark and comes back, and then it's locked.
/// The app's window for snow and animals on other windows. It has none while nobody can be looking.
func perches() -> Int {
    (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? [])
        .filter { $0[kCGWindowOwnerName as String] as? String == "Kudzu" && $0[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.mainMenuWindow)) - 1 }.count
}
func locked() -> Bool { (CGSessionCopyCurrentDictionary() as? [String: Any])?["CGSSessionScreenIsLocked"] as? Bool ?? false }
script("tell application \"Finder\" to close windows"); run("/usr/bin/killall", ["TextEdit"]); wait(1)
run("/usr/bin/open", [bag.path]); wait(7); look("before the dark")
let lit = perches()
run("/usr/bin/pmset", ["displaysleepnow"])
if until(10, { CGDisplayIsAsleep(CGMainDisplayID()) != 0 }) {
    let gone = until(6) { perches() == 0 }
    run("/usr/bin/caffeinate", ["-u", "-t", "3"])
    let awake = until(10) { CGDisplayIsAsleep(CGMainDisplayID()) == 0 }, back = until(8) { perches() == lit }; wait(6); look("after the dark")
    note("Screen off and on: what's on windows leaves and comes back", awake && !locked() ? lit > 0 && gone && back : nil, "windows for it: \(lit), left \(gone), came back \(back), locked \(locked())")
} else { note("Screen off and on: what's on windows leaves and comes back", nil, "this Mac's screen won't go off") }
if !locked() { key(12, [.maskCommand, .maskControl]) }
if until(8, locked) {
    let gone = until(6) { perches() == 0 }; look("locked")
    note("Lock the screen: what's on windows leaves", lit > 0 && gone, "windows for it: \(lit), then \(perches())")
    // The next best thing to unlocking it: the message macOS sends when someone does.
    DistributedNotificationCenter.default().postNotificationName(.init("com.apple.screenIsUnlocked"), object: nil, userInfo: nil, deliverImmediately: true)
    let back = until(8) { perches() == lit }
    note("Told that it's unlocked, which it isn't: what's on windows comes back", lit > 0 && gone && back, "windows for it: \(perches())")
} else { note("Lock the screen: what's on windows leaves", nil, "it wouldn't lock") }
// GitHub doesn't tell what the password is, and macOS doesn't let it be changed without the old one.
note("Unlock it: what's on windows comes back", nil, "nobody here knows the password")
print("Kudzu so far:", run("/bin/ps", ["-axo", "etime,time,rss,comm"]).components(separatedBy: "\n").filter { $0.contains("Kudzu") })

let failed = results.filter { $0.0 == "FAIL" }.count
let table = "| | What | Details |\n|---|---|---|\n" + results.map { "| \($0.0) | \($0.1) | \($0.2.replacingOccurrences(of: "\n", with: " ")) |" }.joined(separator: "\n") + "\n"
try? table.write(to: out.appendingPathComponent("results.md"), atomically: true, encoding: .utf8)
if let s = ProcessInfo.processInfo.environment["GITHUB_STEP_SUMMARY"], let h = FileHandle(forWritingAtPath: s) { h.seekToEndOfFile(); h.write(Data(table.utf8)) }
print("\(failed) failed"); exit(failed == 0 ? 0 : 1)
