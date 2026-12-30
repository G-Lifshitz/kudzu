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
    // A busy Mac may miss the first click.
    if find(top, depth: 3, { get($0, "AXTitle") as? String == path[0] && frame($0).width > 20 }) == nil { key(53); wait(1); click(CGPoint(x: f.midX, y: f.midY)); wait(2) }
    var here = top
    for (i, name) in path.enumerated() {
        guard let e = find(here, depth: 3, { get($0, "AXTitle") as? String == name && get($0, "AXRole") as? String == "AXMenuItem" }), until(6, { if frame(e).width > 20 { return true }; fidget(); return false }) else { look("menu without \(name)"); key(53); key(53); return false }
        // Sideways into a submenu first, or it closes on the way.
        let f = frame(e), x = f.minX + 30
        if i > 0 { glide(to: CGPoint(x: x, y: at.y)) }
        glide(to: CGPoint(x: x, y: f.midY)); wait(1)
        if i == path.count - 1, get(e, "AXEnabled") as? Bool == false { look("menu with \(name) greyed out"); key(53); key(53); key(53); return false }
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

// The scenic background: between the wallpaper and the icons, and in nobody's way.
/// Fills the wallpaper with one colour, so there's no mistaking it.
func hang(_ name: String, _ c: NSColor) {
    let u = out.appendingPathComponent("wallpaper-\(name).png"), b = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 640, pixelsHigh: 400, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: b); c.setFill(); NSRect(x: 0, y: 0, width: 640, height: 400).fill(); NSGraphicsContext.current?.flushGraphics()
    try? b.representation(using: .png, properties: [:])!.write(to: u)
    do { try NSWorkspace.shared.setDesktopImageURL(u, for: NSScreen.main!, options: [.imageScaling: NSImageScaling.scaleAxesIndependently.rawValue]) } catch { print("Wallpaper: \(error)") }
    wait(4)
}
func colours(_ r: CGRect) -> [(r: Double, g: Double, b: Double)] {
    let shot = out.appendingPathComponent("part.png"); defer { try? files.removeItem(at: shot) }
    run("/usr/sbin/screencapture", ["-x", "-R\(Int(r.minX)),\(Int(r.minY)),\(Int(r.width)),\(Int(r.height))", shot.path])
    guard let d = try? Data(contentsOf: shot), let b = NSBitmapImageRep(data: d) else { return [] }
    return (0..<b.pixelsHigh).flatMap { y in (0..<b.pixelsWide).compactMap { x in b.colorAt(x: x, y: y)?.usingColorSpace(.sRGB).map { (Double($0.redComponent), Double($0.greenComponent), Double($0.blueComponent)) } } }
}
/// How much of an empty piece of desktop is the red wallpaper.
func red() -> Double { let c = colours(CGRect(x: 40, y: 300, width: 120, height: 120)); return c.isEmpty ? -1 : Double(c.filter { $0.r > 0.6 && $0.g < 0.35 && $0.b < 0.35 }.count) / Double(c.count) }
/// How far the lightest bit stands out from the darkest, as for text on a page: 1 is not at all, 21 is black on white.
func contrast(_ r: CGRect) -> Double {
    let all = colours(r).map { c -> Double in let l = [c.r, c.g, c.b].map { $0 <= 0.04045 ? $0 / 12.92 : pow(($0 + 0.055) / 1.055, 2.4) }; return 0.2126 * l[0] + 0.7152 * l[1] + 0.0722 * l[2] }.sorted()
    guard all.count > 100 else { return 0 }
    return (all[all.count * 99 / 100] + 0.05) / (all[all.count / 100] + 0.05)
}
/// Everything as large as the screen below the icons and up to them, from the front.
func desktopWindows() -> [(owner: String, layer: Int)] {
    (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).compactMap { w in
        guard let l = w[kCGWindowLayer as String] as? Int, l < -1_000_000, let r = (w[kCGWindowBounds as String] as? NSDictionary).flatMap({ CGRect(dictionaryRepresentation: $0) }), r.width >= screen.width, r.height >= screen.height else { return nil }
        return (w[kCGWindowOwnerName as String] as? String ?? "?", l)
    }
}
/// The colour macOS gives the writing in the menu bar, asked with an icon of our own.
let probe: NSStatusItem = { _ = NSApplication.shared.setActivationPolicy(.accessory); let i = NSStatusBar.system.statusItem(withLength: 24); i.button?.title = "A"; return i }()
func barWriting() -> String { (probe.button?.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua, .vibrantLight, .vibrantDark])?.rawValue ?? "?").replacingOccurrences(of: "NSAppearanceName", with: "") }
/// An empty piece of the menu bar, and what it's written for.
func barLook() -> String {
    let c = colours(CGRect(x: screen.midX - 30, y: 6, width: 60, height: 8)); guard !c.isEmpty else { return "?" }
    func mean(_ v: (Double, Double, Double) -> Double) -> Int { Int(c.reduce(0) { $0 + v($1.r, $1.g, $1.b) } / Double(c.count) * 255) }
    return "bar \(mean { r, _, _ in r }) \(mean { _, g, _ in g }) \(mean { _, _, b in b }), \(barWriting()), wallpaper \(NSWorkspace.shared.desktopImageURL(for: NSScreen.main!)?.lastPathComponent ?? "?")"
}
func inOrder(_ when: String) {
    let all = desktopWindows(), under = Int(CGWindowLevelForKey(.desktopIconWindow)) - 1
    let ours = all.firstIndex { $0.owner == "Kudzu" && $0.layer == under }, icons = all.lastIndex { $0.owner == "Finder" }, paper = all.firstIndex { $0.owner == "Wallpaper" || ($0.owner == "Dock" && $0.layer < under) }
    note("Background between the icons and the wallpaper, \(when)", ours != nil && icons != nil && paper != nil && icons! < ours! && ours! < paper!, all.map { "\($0.owner) \($0.layer)" }.joined(separator: ", "))
}
/// The switch in Settings, clicked.
func switchBackground(_ on: Bool) -> Bool {
    func isOn() -> Bool { run("/usr/bin/defaults", ["read", kudzu, "background"]).hasPrefix("1") }
    guard isOn() != on else { return true }
    guard choose(["Settings…"]), until(6, { app(kudzu).flatMap { get($0, "AXFocusedWindow") } != nil }), let k = app(kudzu), let w = get(k, "AXFocusedWindow") else { look("no settings"); return false }
    let win = w as! AXUIElement
    if let tab = find(win, { get($0, "AXTitle") as? String == "Scenery" && ["AXButton", "AXRadioButton"].contains(get($0, "AXRole") as? String ?? "") }) { let f = frame(tab); click(CGPoint(x: f.midX, y: f.midY)); wait(2) }
    var boxes: [AXUIElement] = [], line: AXUIElement?
    _ = find(win, depth: 20) { e in
        if ["AXCheckBox", "AXSwitch"].contains(get(e, "AXRole") as? String ?? "") { boxes.append(e) }
        if line == nil, ["AXTitle", "AXValue", "AXDescription"].contains(where: { (get(e, $0) as? String)?.contains("Scenic background") ?? false }) { line = e }
        return false
    }
    look("settings")
    if let line, let box = boxes.min(by: { abs(frame($0).midY - frame(line).midY) < abs(frame($1).midY - frame(line).midY) }) {
        let f = frame(box); click(CGPoint(x: f.maxX - min(18, f.width / 2), y: f.midY)); wait(1.5)
        if isOn() != on { print("The click missed \(f)"); AXUIElementPerformAction(box, "AXPress" as CFString); wait(1.5) }
    } else { print("No switch among \(boxes.count), line \(line != nil)") }
    look("settings \(on ? "on" : "off")")
    key(13, .maskCommand); wait(1)
    return isOn() == on
}
func launch() { run("/usr/bin/open", ["--stdout", out.appendingPathComponent("kudzu.log").path, "--stderr", out.appendingPathComponent("kudzu-errors.log").path, "/Applications/Kudzu.app", "--args", "--debug"]); wait(8) }
/// Clicks the wallpaper with a window open, and says whether the window made way.
func clickShowsDesktop() -> (Bool, String) {
    run("/usr/bin/open", ["-a", "TextEdit", bagged("aside.txt").path])
    guard until(15, { !windows(of: "TextEdit").isEmpty }), let w = app("com.apple.TextEdit").flatMap({ get($0, "AXFocusedWindow") }) else { return (false, "no window") }
    var p = CGPoint(x: screen.maxX - 520, y: 120), z = CGSize(width: 460, height: 260)
    AXUIElementSetAttributeValue(w as! AXUIElement, "AXSize" as CFString, AXValueCreate(.cgSize, &z)!); AXUIElementSetAttributeValue(w as! AXUIElement, "AXPosition" as CFString, AXValueCreate(.cgPoint, &p)!)
    wait(1.5)
    let was = windows(of: "TextEdit").first ?? .zero
    click(CGPoint(x: 100, y: 420)); wait(2)
    let now = windows(of: "TextEdit").first; look("clicked the wallpaper")
    let aside = now.map { abs($0.minX - was.minX) + abs($0.minY - was.minY) > 60 } ?? true
    if aside { click(CGPoint(x: 100, y: 420)); wait(2) }
    run("/usr/bin/killall", ["TextEdit"]); wait(1)
    return (aside, "\(was) then \(now.map { "\($0)" } ?? "gone")")
}
func bagged(_ name: String) -> URL { let bag = home.appendingPathComponent("Bag"); try? files.createDirectory(at: bag, withIntermediateDirectories: true); let u = bag.appendingPathComponent(name); try? Data("x".utf8).write(to: u); return u }

func tryBackground() {
    let own = NSWorkspace.shared.desktopImageURL(for: NSScreen.main!)
    put("fresh.txt", days: 0, at: CGPoint(x: 300, y: 340)); script("tell application \"Finder\" to close windows"); wait(3)
    func light(_ l: String) { note("Preview > Time of Day > \(l)", choose(["Preview", "Time of Day", l])); wait(3) }
    light("Day"); hang("red", .init(srgbRed: 1, green: 0, blue: 0, alpha: 1)); glide(to: CGPoint(x: screen.midX, y: 200))
    let at = icon("fresh.txt") ?? CGPoint(x: 300, y: 340)
    func seen(_ name: String, covered: Bool) {
        glide(to: CGPoint(x: screen.midX, y: 200)); wait(1); look(name)
        let r = red(), p = paper(at: at)
        note("\(name): wallpaper \(covered ? "covered" : "there"), icon there", (covered ? r == 0 : r > 0.9) && p > 0.4, String(format: "%.0f%% red, %.0f%% of the icon", r * 100, p * 100))
    }
    seen("Background off", covered: false)
    run("/usr/bin/defaults", ["write", "com.apple.WindowManager", "EnableStandardClickToShowDesktop", "-bool", "true"]); run("/usr/bin/killall", ["WindowManager"]); wait(3)
    let without = clickShowsDesktop()
    note("Switch it on in Settings", switchBackground(true))
    wait(2); seen("Background on", covered: true); inOrder("switched on")

    // Finder still has the mouse.
    click(CGPoint(x: 100, y: 420), .right); wait(1.5); look("right-clicked the background")
    let menus = (CGWindowListCopyWindowInfo(.optionOnScreenOnly, kCGNullWindowID) as? [[String: Any]] ?? []).filter { $0[kCGWindowOwnerName as String] as? String == "Finder" && $0[kCGWindowLayer as String] as? Int == Int(CGWindowLevelForKey(.popUpMenuWindow)) }
    note("Right-click on the background is Finder's", !menus.isEmpty); key(53); wait(1)
    let to = CGPoint(x: at.x - 160, y: at.y + 120)
    drag(at, to: to); wait(2); let moved = icon("fresh.txt"); look("dragged across the background")
    note("Drag a file across the background", moved.map { hypot($0.x - to.x, $0.y - to.y) < 70 } ?? false, "\(at) to \(moved.map { "\($0)" } ?? "?")")
    script("tell application \"Finder\" to set desktop position of item \"fresh.txt\" of desktop to {300, 340}"); wait(2)
    let with = clickShowsDesktop()
    note("Click the wallpaper to show the desktop", without.0 ? with.0 : nil, "without the background \(without), with it \(with)")
    run("/usr/bin/defaults", ["write", "com.apple.WindowManager", "EnableStandardClickToShowDesktop", "-bool", "false"]); run("/usr/bin/killall", ["WindowManager"]); wait(3)

    // Another Space.
    run("/usr/bin/open", ["-a", "TextEdit", bagged("space.txt").path]); _ = until(15) { !windows(of: "TextEdit").isEmpty }
    run("/usr/bin/open", ["-a", "Mission Control"]); wait(3)
    let plus = app("com.apple.dock").flatMap { find($0, depth: 8) { get($0, "AXIdentifier") as? String == "mc.spaces.add" } }
    look("mission control")
    if let plus { AXUIElementPerformAction(plus, "AXPress" as CFString); wait(2) }
    key(53); wait(2)
    key(124, [.maskControl, .maskSecondaryFn, .maskNumericPad]); wait(0.35); look("between two Spaces"); wait(2.5)
    // The text stays behind on the first one.
    let gone = windows(of: "TextEdit").isEmpty
    run("/usr/bin/killall", ["TextEdit"]); wait(1)
    if gone { seen("Another Space", covered: true); inOrder("on another Space") } else { note("Another Space", nil, "couldn't get to one, button \(plus != nil)") }
    key(123, [.maskControl, .maskSecondaryFn, .maskNumericPad]); wait(3)

    run("/usr/bin/killall", ["Finder"]); wait(8)
    seen("After Finder starts again", covered: true); inOrder("after Finder starts again")

    // macOS colours the menu bar by the wallpaper, and no longer looks once it's covered.
    // So it changes while the background is away.
    let names = CGRect(x: at.x - 34, y: at.y + 34, width: 68, height: 18), bar = CGRect(x: 40, y: 3, width: 220, height: 18)
    print("Reduce Transparency \(NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency)")
    for (name, c) in [("white", NSColor.white), ("black", .black)] {
        let away = choose(["Show Kudzu"]); wait(2); hang(name, c); let bare = barLook()
        note("Show Kudzu over a \(name) wallpaper", choose(["Show Kudzu"]) && away); wait(3)
        for l in ["Day", "Night"] {
            light(l); glide(to: CGPoint(x: screen.midX, y: 200)); wait(1); look("\(name) wallpaper under it, \(l)")
            let n = contrast(names), b = contrast(bar)
            note("Names and menu bar readable, \(name) wallpaper, \(l)", n > 3 && b > 3, String(format: "names %.1f, menu bar %.1f, ", n, b) + "\(barLook()); without it \(bare)")
        }
    }
    light("Day"); hang("red-again", .init(srgbRed: 1, green: 0, blue: 0, alpha: 1))
    note("Show Kudzu, off", choose(["Show Kudzu"])); wait(2); seen("Kudzu hidden", covered: false)
    note("Show Kudzu, on", choose(["Show Kudzu"])); wait(4); seen("Kudzu shown again", covered: true)
    note("Quit", choose(["Quit Kudzu"]) && until(8) { app(kudzu) == nil }); wait(1); seen("Kudzu quit", covered: false)
    launch(); light("Day"); seen("Kudzu opened again", covered: true)
    note("Switch it off in Settings", switchBackground(false)); wait(1); seen("Background off again", covered: false)
    note("No window left behind", !desktopWindows().contains { $0.owner == "Kudzu" && $0.layer < Int(CGWindowLevelForKey(.desktopIconWindow)) })
    if let own { try? NSWorkspace.shared.setDesktopImageURL(own, for: NSScreen.main!); wait(3) }
    run("/usr/bin/killall", ["Kudzu"]); wait(1); launch()
}

func finish() -> Never {
    let failed = results.filter { $0.0 == "FAIL" }.count
    let table = "| | What | Details |\n|---|---|---|\n" + results.map { "| \($0.0) | \($0.1) | \($0.2.replacingOccurrences(of: "\n", with: " ")) |" }.joined(separator: "\n") + "\n"
    try? table.write(to: out.appendingPathComponent("results.md"), atomically: true, encoding: .utf8)
    if let s = ProcessInfo.processInfo.environment["GITHUB_STEP_SUMMARY"], let h = FileHandle(forWritingAtPath: s) { h.seekToEndOfFile(); h.write(Data(table.utf8)) }
    print("\(failed) failed"); exit(failed == 0 ? 0 : 1)
}
if ProcessInfo.processInfo.environment["ONLY"] == "background" { tryBackground(); finish() }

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
/// macOS saves the screenshot when the thumbnail leaves. Until then there's something to drag.
func saved() -> Int { ((try? files.contentsOfDirectory(atPath: home.appendingPathComponent("Pictures/Shots").path)) ?? []).filter { !$0.hasPrefix(".") }.count }
let before = Set((try? files.contentsOfDirectory(atPath: desktop.path)) ?? [])
var held = false, tries = 0
// Only one that had gone before the mouse got there is tried again, never a drag that failed.
while !held, tries < 3 {
    tries += 1; let had = saved()
    glide(to: CGPoint(x: screen.maxX - 90, y: screen.maxY - 200)); key(20, [.maskCommand, .maskShift]); wait(2)
    held = drag(CGPoint(x: screen.maxX - 90, y: screen.maxY - 70), to: CGPoint(x: 150, y: 560), still: { saved() == had })
    if !held { wait(6) }
}
let landed = held && until(8) { !Set((try? files.contentsOfDirectory(atPath: desktop.path)) ?? []).subtracting(before).filter { $0.hasSuffix(".png") }.isEmpty }
note("Drag a screenshot's thumbnail", landed, "try \(tries), held \(held), \(saved()) in the screenshots folder"); look("after thumbnail")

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

// What the scenery costs while it can be seen, animals and all.
func used() -> Double {   // seconds of processor time so far
    let t = run("/bin/ps", ["-axo", "time,comm"]).components(separatedBy: "\n").first { $0.hasSuffix("MacOS/Kudzu") } ?? ""
    return t.split(separator: " ").first.map { $0.split(separator: ":").reduce(0) { $0 * 60 + (Double($1) ?? 0) } } ?? 0
}
script("tell application \"Finder\" to close windows"); wait(4)
let from = used(); wait(30)
let percent = (used() - from) / 30 * 100
let pid = NSRunningApplication.runningApplications(withBundleIdentifier: kudzu).first?.processIdentifier ?? 0
// What Activity Monitor calls Memory.
let memory = run("/usr/bin/top", ["-l", "1", "-pid", "\(pid)", "-stats", "mem"]).split(separator: "\n").last.map { String($0).trimmingCharacters(in: .whitespaces) } ?? ""
let megabytes = memory.hasSuffix("K") ? 1 : memory.hasSuffix("M") || memory.hasSuffix("M+") || memory.hasSuffix("M-") ? Double(memory.prefix { $0.isNumber }) ?? 999 : 999
note("Under 1% of a processor and 100 MB", percent < 1 && megabytes < 100, String(format: "%.1f%% over half a minute, ", percent) + memory)

tryBackground()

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

finish()
