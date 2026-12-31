// Films the real app on a real desktop, used by a hand that moves like a person's.
// Run by film.sh on a GitHub Mac. Never on yours: it takes over the screen and mouse.
// Every scene gives a film, and a list of where the pointer was and what happened when.
import AppKit
import AVFoundation
import ScreenCaptureKit

guard ProcessInfo.processInfo.environment["RUNNER_ENVIRONMENT"] == "github-hosted" else { print("Only on a GitHub Mac."); exit(1) }

let out = URL(fileURLWithPath: CommandLine.arguments[1]), wanted = Array(CommandLine.arguments.dropFirst(2))
let files = FileManager.default, home = files.homeDirectoryForCurrentUser, desktop = home.appendingPathComponent("Desktop")
func wait(_ s: Double) {
    let end = Date().addingTimeInterval(s)
    RunLoop.current.run(until: end)
    if end.timeIntervalSinceNow > 0 { Thread.sleep(until: end) }   // with nothing to wait for it comes back at once
}
@discardableResult func until(_ most: Double, _ done: () -> Bool) -> Bool {
    let end = Date().addingTimeInterval(most)
    while Date() < end { if done() { return true }; wait(0.1) }
    return done()
}
func say(_ s: String) { print(s); fflush(stdout) }

// MARK: Camera

/// Writes one part of the screen to a file, pointer and all.
final class Camera: NSObject, SCStreamOutput, SCStreamDelegate {
    private var stream: SCStream?, writer: AVAssetWriter?, input: AVAssetWriterInput?, notes: [[String: Any]] = [], path: [[Double]] = []
    private var began: Date?, first: CMTime?, name = "", part = CGRect.zero
    private let queue = DispatchQueue(label: "camera")
    private(set) var frames = 0, slowest = 0.0, last = 0.0

    func start(_ name: String, _ part: CGRect) -> Bool {
        self.name = name; self.part = part; notes = []; path = []; frames = 0; slowest = 0; last = 0; first = nil; began = nil
        var content: SCShareableContent?, asked = false
        SCShareableContent.getWithCompletionHandler { c, e in content = c; asked = true; if let e { say("Camera: \(e)") } }
        until(15) { asked }
        guard let display = content?.displays.first(where: { $0.displayID == CGMainDisplayID() }) else { return false }
        let k = scale(), wide = Int(part.width * k) / 2 * 2, high = Int(part.height * k) / 2 * 2
        let c = SCStreamConfiguration()
        c.sourceRect = part; c.width = wide; c.height = high; c.showsCursor = true; c.queueDepth = 8
        c.minimumFrameInterval = CMTime(value: 1, timescale: 60); c.pixelFormat = kCVPixelFormatType_32BGRA; c.colorSpaceName = CGColorSpace.sRGB
        let url = out.appendingPathComponent(name + ".mp4"); try? files.removeItem(at: url)
        guard let w = try? AVAssetWriter(outputURL: url, fileType: .mp4) else { return false }
        let i = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: wide, AVVideoHeightKey: high,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: min(40_000_000, wide * high * 14), AVVideoMaxKeyFrameIntervalKey: 60]])
        i.expectsMediaDataInRealTime = true; w.add(i)
        guard w.startWriting() else { say("Camera: \(String(describing: w.error))"); return false }
        writer = w; input = i
        let s = SCStream(filter: SCContentFilter(display: display, excludingWindows: []), configuration: c, delegate: self)
        try? s.addStreamOutput(self, type: .screen, sampleHandlerQueue: queue)
        var answer: Bool?
        s.startCapture { e in if let e { say("Camera: \(e)") }; answer = e == nil }
        until(15) { answer != nil }
        stream = s
        return answer == true && until(5) { self.frames > 0 }
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) { say("Camera stopped: \(error)") }

    func stream(_ stream: SCStream, didOutputSampleBuffer b: CMSampleBuffer, of type: SCStreamOutputType) {
        guard let info = (CMSampleBufferGetSampleAttachmentsArray(b, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]])?.first,
              info[.status] as? Int == SCFrameStatus.complete.rawValue, let input, let writer else { return }
        let t = CMSampleBufferGetPresentationTimeStamp(b)
        if first == nil {
            first = t; writer.startSession(atSourceTime: t)
            // The frame's own clock, so the notes match the film.
            began = Date().addingTimeInterval(-(CMClockGetTime(CMClockGetHostTimeClock()) - t).seconds)
        }
        guard input.isReadyForMoreMediaData, input.append(b) else { return }
        let now = (t - first!).seconds
        if frames > 0 { slowest = max(slowest, now - last) }
        last = now; frames += 1
    }

    private var now: Double? { began.map { Date().timeIntervalSince($0) } }
    func note(_ what: String) { if let now { notes.append(["at": now, "what": what]); say(String(format: "  %.1fs %@", now, what)) } }
    func pointer(_ p: CGPoint) { if let now, now - (path.last?[0] ?? -1) > 0.015 { path.append([now, p.x, p.y]) } }

    func stop() {
        let long = now ?? 0; var done = false
        stream?.stopCapture { _ in done = true }; until(10) { done }
        stream = nil; done = false
        queue.sync { input?.markAsFinished() }
        writer?.finishWriting { done = true }; until(60) { done }
        say(String(format: "%@: %.1f seconds, %d frames, longest gap %.2f", name, long, frames, slowest))
        let all: [String: Any] = ["part": [part.minX, part.minY, part.width, part.height], "seconds": long, "notes": notes, "pointer": path]
        try? JSONSerialization.data(withJSONObject: all).write(to: out.appendingPathComponent(name + ".json"))
        began = nil
    }
}
let camera = Camera()

func scale() -> Double { CGDisplayCopyDisplayMode(CGMainDisplayID()).map { Double($0.pixelWidth) / Double($0.width) } ?? 1 }

// MARK: Hand

let source = CGEventSource(stateID: .hidSystemState)
var at = CGPoint(x: 960, y: 500)
func post(_ t: CGEventType, _ p: CGPoint, _ b: CGMouseButton = .left, clicks: Int64 = 1) {
    let e = CGEvent(mouseEventSource: source, mouseType: t, mouseCursorPosition: p, mouseButton: b)!
    if t != .mouseMoved { e.setIntegerValueField(.mouseEventClickState, value: clicks) }
    e.flags = []; e.post(tap: .cghidEventTap); at = p; camera.pointer(p)
}

/// One sweep along a slight curve: quick to leave, slow to arrive, never quite steady.
private func sweep(to p: CGPoint, _ t: CGEventType, _ seconds: Double, bend: Double) {
    let a = at, dx = p.x - a.x, dy = p.y - a.y, start = Date(), shake = Double.random(in: 0...6)
    func bent(_ q: Double, _ k: Double) -> CGPoint { CGPoint(x: a.x + dx * q - dy * k, y: a.y + dy * q + dx * k) }
    let b = bent(0.3, bend), c = bent(0.72, bend * 0.6)
    while true {
        let q = min(1, Date().timeIntervalSince(start) / seconds), w = pow(q, 0.8), s = w * w * w * (10 - 15 * w + 6 * w * w), r = 1 - s, near = min(1, (1 - s) * 6)
        let x = r * r * r * a.x + 3 * r * r * s * b.x + 3 * r * s * s * c.x + s * s * s * p.x, y = r * r * r * a.y + 3 * r * r * s * b.y + 3 * r * s * s * c.y + s * s * s * p.y
        post(t, CGPoint(x: x + sin(q * 17 + shake) * 0.7 * near, y: y + sin(q * 13 + shake * 2) * 0.7 * near))
        if q >= 1 { return }
        wait(0.008)
    }
}
/// The further it is, the longer it takes, but not by much. A long way is often a little too far at first.
func reach(_ p: CGPoint, _ t: CGEventType = .mouseMoved, pace: Double = 1) {
    let far = hypot(p.x - at.x, p.y - at.y)
    guard far > 1 else { return }
    let seconds = (0.22 + 0.15 * log2(1 + far / 40)) * pace * .random(in: 0.92...1.1), bend = Double.random(in: 0.04...0.11) * (Bool.random() ? 1 : -1)
    if t == .mouseMoved, far > 260 {
        let over = Double.random(in: 5...12) / far
        sweep(to: CGPoint(x: p.x + (p.x - at.x) * over + .random(in: -4...4), y: p.y + (p.y - at.y) * over + .random(in: -4...4)), t, seconds, bend: bend)
        wait(.random(in: 0.05...0.1))
        sweep(to: p, t, .random(in: 0.16...0.24), bend: 0)
    } else { sweep(to: p, t, seconds, bend: bend) }
}
/// Waits the way a hand does: mostly still, with a nudge now and then.
func rest(_ seconds: Double) {
    let end = Date().addingTimeInterval(seconds)
    while end.timeIntervalSinceNow > 0 {
        wait(min(end.timeIntervalSinceNow, .random(in: 0.7...1.8)))
        if end.timeIntervalSinceNow > 0.4 { sweep(to: CGPoint(x: at.x + .random(in: -4...4), y: at.y + .random(in: -3...3)), .mouseMoved, .random(in: 0.12...0.3), bend: 0) }
    }
}
func press(_ b: CGMouseButton = .left, times: Int = 1) {
    for n in 1...times {
        post(b == .left ? .leftMouseDown : .rightMouseDown, at, b, clicks: Int64(n)); wait(.random(in: 0.06...0.1))
        post(b == .left ? .leftMouseUp : .rightMouseUp, at, b, clicks: Int64(n)); if n < times { wait(.random(in: 0.08...0.12)) }
    }
}
func click(_ p: CGPoint, _ b: CGMouseButton = .left, times: Int = 1) { reach(p); wait(.random(in: 0.18...0.35)); press(b, times: times) }
func key(_ code: CGKeyCode, _ flags: CGEventFlags = []) {
    for down in [true, false] { let e = CGEvent(keyboardEventSource: source, virtualKey: code, keyDown: down)!; e.flags = flags; e.post(tap: .cghidEventTap); wait(0.05) }
}
func type(_ s: String) {
    for c in s {
        for down in [true, false] { let e = CGEvent(keyboardEventSource: source, virtualKey: c == "\n" ? 36 : 0, keyDown: down)!; if c != "\n" { let u = Array(String(c).utf16); e.keyboardSetUnicodeString(stringLength: u.count, unicodeString: u) }; e.flags = []; e.post(tap: .cghidEventTap) }
        wait(c == " " ? .random(in: 0.07...0.16) : ".,\n".contains(c) ? .random(in: 0.25...0.5) : .random(in: 0.045...0.12))
    }
}

// MARK: Eyes, as in hands-on.swift

@discardableResult func run(_ tool: String, _ a: [String]) -> String {
    let p = Process(), pipe = Pipe()
    p.executableURL = URL(fileURLWithPath: tool); p.arguments = a; p.standardOutput = pipe; p.standardError = pipe
    try? p.run(); let d = pipe.fileHandleForReading.readDataToEndOfFile(); p.waitUntilExit()
    return String(decoding: d, as: UTF8.self)
}
func still(_ name: String) { run("/usr/sbin/screencapture", ["-x", "-C", out.appendingPathComponent(name + ".png").path]) }
@discardableResult func script(_ s: String) -> String { run("/usr/bin/osascript", ["-e", s]).trimmingCharacters(in: .whitespacesAndNewlines) }
var logFile = ""
func log() -> String { (try? String(contentsOfFile: logFile, encoding: .utf8)) ?? "" }
func presses(_ what: String) -> Int { log().components(separatedBy: "Pressed: \(what)").count - 1 }
/// Changing the folder makes the app look again and say what it sees.
func nudge() { let f = desktop.appendingPathComponent(".nudge"); try? Data().write(to: f); wait(0.6); try? files.removeItem(at: f); wait(1.2) }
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
func middle(_ f: CGRect) -> CGPoint { CGPoint(x: f.midX + .random(in: -4...4), y: f.midY + .random(in: -2...2)) }
func app(_ id: String) -> AXUIElement? { NSRunningApplication.runningApplications(withBundleIdentifier: id).first.map { AXUIElementCreateApplication($0.processIdentifier) } }
func find(_ e: AXUIElement, depth: Int = 25, _ ok: (AXUIElement) -> Bool) -> AXUIElement? {
    if ok(e) { return e }
    guard depth > 0 else { return nil }
    for c in get(e, "AXChildren") as? [AXUIElement] ?? [] { if let hit = find(c, depth: depth - 1, ok) { return hit } }
    return nil
}
func under(_ p: CGPoint) -> AXUIElement? { var e: AXUIElement?; AXUIElementCopyElementAtPosition(AXUIElementCreateSystemWide(), Float(p.x), Float(p.y), &e); return e }
func named(_ name: String, _ role: String? = nil) -> (AXUIElement) -> Bool {
    { e in (role == nil || get(e, "AXRole") as? String == role) && ["AXTitle", "AXDescription", "AXValue"].contains { get(e, $0) as? String == name } }
}
let kudzu = "app.desktopjungle.DesktopJungle", textEdit = "com.apple.TextEdit"
/// An ordinary window, not the ones the scenery is drawn in.
func front(_ id: String) -> AXUIElement? { app(id).flatMap { (get($0, "AXWindows") as? [AXUIElement])?.first { get($0, "AXCloseButton") != nil } } }
func move(_ w: AXUIElement, to f: CGRect) {
    var p = f.origin, z = f.size
    AXUIElementSetAttributeValue(w, "AXPosition" as CFString, AXValueCreate(.cgPoint, &p)!)
    AXUIElementSetAttributeValue(w, "AXSize" as CFString, AXValueCreate(.cgSize, &z)!)
}
/// Chooses from the app's menu bar menu.
func choose(_ name: String) -> Bool {
    guard let k = app(kudzu), let bar = get(k, "AXExtrasMenuBar"), let top = (get(bar as! AXUIElement, "AXChildren") as? [AXUIElement])?.first else { return false }
    click(middle(frame(top))); wait(0.8)
    guard let e = find(top, depth: 3, named(name, "AXMenuItem")), until(5, { frame(e).width > 20 }) else { key(53); return false }
    let f = frame(e); reach(CGPoint(x: f.minX + .random(in: 50...80), y: f.midY)); wait(0.35); press(); wait(0.6)
    return true
}

// MARK: The desktop

/// Files that never were anyone's.
struct File { let name: String, days: Double, x: Double, y: Double, text: String }
func age(_ u: URL, _ days: Double) {
    let date = Date().addingTimeInterval(-days * 86_400 - 60)
    try? files.setAttributes([.creationDate: date, .modificationDate: date], ofItemAtPath: u.path)
    var list = attrlist(); list.bitmapcount = UInt16(ATTR_BIT_MAP_COUNT); list.commonattr = attrgroup_t(ATTR_CMN_ADDEDTIME)
    var time = timespec(tv_sec: Int(date.timeIntervalSince1970), tv_nsec: 0)
    setattrlist(u.path, &list, &time, MemoryLayout<timespec>.size, 0)
}
func picture(_ w: Int, _ h: Int, _ draw: (CGContext, Double, Double) -> Void) -> Data {
    let c = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    draw(c, Double(w), Double(h))
    return NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!
}
func colour(_ hex: UInt32, _ a: Double = 1) -> CGColor { CGColor(srgbRed: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: a) }
func fade(_ c: CGContext, _ list: [UInt32], from: CGPoint, to: CGPoint) {
    c.drawLinearGradient(CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB)!, colors: list.map { colour($0) } as CFArray, locations: nil)!, start: from, end: to, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
}
/// A plain picture behind it all, of nothing in particular.
func hangPicture() {
    let u = out.appendingPathComponent("wallpaper.png")
    try? picture(3840, 2160) { c, w, h in
        fade(c, [0x35566E, 0x5F8597, 0xC9B79C], from: CGPoint(x: 0, y: h), to: CGPoint(x: w * 0.35, y: 0))
        for (k, a) in [(0.62, 0x2F5468), (0.44, 0x3F6A78), (0.27, 0x2B4C5C)] as [(Double, UInt32)] {
            c.beginPath(); c.move(to: .zero); c.addLine(to: CGPoint(x: 0, y: h * k))
            c.addCurve(to: CGPoint(x: w, y: h * (k + 0.1)), control1: CGPoint(x: w * 0.35, y: h * (k + 0.28)), control2: CGPoint(x: w * 0.6, y: h * (k - 0.24)))
            c.addLine(to: CGPoint(x: w, y: 0)); c.closePath(); c.setFillColor(colour(a, 0.42)); c.fillPath()
        }
    }.write(to: u)
    do { try NSWorkspace.shared.setDesktopImageURL(u, for: NSScreen.main!) } catch { say("Wallpaper: \(error)") }
}
func put(_ list: [File]) {
    for f in list {
        let u = desktop.appendingPathComponent(f.name)
        switch u.pathExtension {
        case "": try? files.createDirectory(at: u, withIntermediateDirectories: false)
        case "png": try? picture(600, 420) { c, w, h in
            fade(c, [0x5B3E8C, 0xE8804A, 0xF7D070], from: CGPoint(x: 0, y: h), to: .zero)
            c.setFillColor(colour(0xFFF6DC)); c.fillEllipse(in: CGRect(x: 240, y: 90, width: 120, height: 120)); c.setFillColor(colour(0x33204F)); c.fill(CGRect(x: 0, y: 0, width: w, height: 140))
        }.write(to: u)
        default: try? Data(f.text.utf8).write(to: u)
        }
    }
    wait(2)
    let said = script("tell application \"Finder\"\n" + list.map { "set desktop position of item \"\($0.name)\" of desktop to {\(Int($0.x)), \(Int($0.y))}" }.joined(separator: "\n") + "\nend tell")
    if !said.isEmpty { say("Finder: \(said)") }
    wait(1)
    for f in list { age(desktop.appendingPathComponent(f.name), f.days) }
}
/// A desktop with these files, and the app started afresh on it. Always by day: the app follows the clock, and that's UTC here.
func begin(_ scene: String, _ scenery: String, _ list: [File], off: [String] = [], with: [String] = []) {
    say("\n\(scene)")
    run("/usr/bin/killall", ["TextEdit"]); run("/usr/bin/killall", ["Kudzu"]); wait(1)
    for f in (try? files.contentsOfDirectory(at: desktop, includingPropertiesForKeys: nil)) ?? [] { try? files.removeItem(at: f) }
    // Or it takes a new file for an old one of the same name.
    run("/usr/bin/killall", ["Finder"]); wait(5)
    put(list)
    run("/usr/bin/defaults", ["delete", kudzu])
    run("/usr/bin/defaults", ["write", kudzu, "setupDone", "-bool", "true"])
    // These Macs are always busy, and then the animals rest. Everything else stays on.
    run("/usr/bin/defaults", ["write", kudzu, "effectsOff", "-array", "heat"] + off)
    run("/usr/bin/defaults", ["write", kudzu, "scenery", scenery])
    logFile = out.appendingPathComponent(scene + ".log").path
    run("/usr/bin/open", ["--stdout", logFile, "/Applications/Kudzu.app", "--args", "--debug", "-light", "day"] + with)
    wait(7); nudge()
}

// MARK: Scenes

let mess = [
    File(name: "gym plan.txt", days: 340, x: 590, y: 790, text: "GYM PLAN\n\nmonday: legs\ntuesday: rest\nwednesday: rest\nthursday: rest\nfriday: think about gym"),
    File(name: "sunset.png", days: 130, x: 330, y: 300, text: ""),
    File(name: "learn guitar", days: 210, x: 460, y: 330, text: ""),
    File(name: "slides_final_2.txt", days: 44, x: 590, y: 290, text: "slides"),
    File(name: "old receipts", days: 75, x: 725, y: 340, text: ""),
    File(name: "my novel.txt", days: 110, x: 320, y: 460, text: "MY NOVEL\n\nchapter 1\n\n(finish later)"),
    File(name: "ideas.txt", days: 58, x: 470, y: 500, text: "app but for frogs"),
    File(name: "untitled folder", days: 160, x: 605, y: 455, text: ""),
    File(name: "shopping.txt", days: 16, x: 735, y: 520, text: "a bigger desk"),
    File(name: "misc", days: 400, x: 330, y: 640, text: ""),
    File(name: "misc 2", days: 25, x: 470, y: 670, text: ""),
    File(name: "todo.txt", days: 0, x: 735, y: 690, text: "1. tidy desktop"),
]

func opening() {
    begin("opening", "jungle", mess)
    post(.mouseMoved, CGPoint(x: 790, y: 880)); still("opening before")
    guard camera.start("opening", CGRect(x: 180, y: 0, width: 760, height: 1080)) else { return say("no film") }
    rest(1.5)
    // A look around first.
    reach(CGPoint(x: 600, y: 420)); rest(0.8); reach(CGPoint(x: 370, y: 590)); rest(0.9)
    reach(CGPoint(x: 593, y: 793)); wait(0.6); camera.note("open"); press(times: 2)
    until(15) { front(textEdit) != nil }; camera.note("opened \(front(textEdit).map(frame) ?? .zero)")
    rest(5)
    if let w = front(textEdit), let b = get(w, "AXCloseButton") { click(middle(frame(b as! AXUIElement))); camera.note("closed") }
    rest(2.5)
    let left = standing("relic"); camera.note("relics \(left)")
    if let p = left.first { click(CGPoint(x: p.x + 3, y: p.y + 14)); camera.note("stone clicked"); rest(4.5) }
    camera.stop(); still("opening after")
}

func scenery() {
    begin("scenery", "jungle", [
        File(name: "learn guitar", days: 210, x: 1400, y: 640, text: ""), File(name: "my novel.txt", days: 110, x: 1540, y: 640, text: "chapter 1"), File(name: "misc", days: 400, x: 1680, y: 640, text: ""),
        File(name: "ideas.txt", days: 58, x: 1400, y: 800, text: "app but for frogs"), File(name: "untitled folder", days: 160, x: 1540, y: 800, text: ""), File(name: "gym plan.txt", days: 340, x: 1680, y: 800, text: "friday: think about gym"),
    ])
    // The first time a menu opens it's slow.
    if let k = app(kudzu), let bar = get(k, "AXExtrasMenuBar"), let top = (get(bar as! AXUIElement, "AXChildren") as? [AXUIElement])?.first { click(middle(frame(top))); wait(6); key(53); wait(1) }
    post(.mouseMoved, CGPoint(x: 1300, y: 420))
    guard camera.start("scenery", CGRect(x: 0, y: 0, width: 1920, height: 1080)) else { return say("no film") }
    rest(1)
    camera.note("menu"); if !choose("Settings…") { camera.note("no Settings in the menu") }
    until(8) { front(kudzu) != nil }; rest(1)
    guard let w = front(kudzu) else { camera.stop(); return say("no window") }
    camera.note("settings \(frame(w))")
    if let tab = find(w, { named("Scenery")($0) && ["AXButton", "AXRadioButton"].contains(get($0, "AXRole") as? String ?? "") }) { click(middle(frame(tab))) } else { camera.note("no Scenery page") }
    rest(1.8); camera.note("page \(frame(w))")
    for name in ["Ocean", "Winter", "Desert", "Autumn", "Summer", "Spring", "Forest", "Jungle"] {
        guard let card = find(w, named(name, "AXButton")) else { camera.note("no \(name)"); continue }
        let f = frame(card); reach(CGPoint(x: f.midX + .random(in: -14...14), y: f.midY + .random(in: -12...10))); wait(0.25)
        camera.note(name); press(); rest(3.4)
    }
    camera.stop(); still("scenery after")
}

func window() {
    begin("window", "snow", [])
    let report = home.appendingPathComponent("report.txt"); try? Data().write(to: report)
    run("/usr/bin/open", ["-a", "TextEdit", report.path]); until(10) { front(textEdit) != nil }; wait(1)
    guard let w = front(textEdit) else { return say("no window") }
    move(w, to: CGRect(x: 730, y: 470, width: 470, height: 330)); wait(0.5)
    let f = frame(w); say("window \(f)")
    post(.mouseMoved, CGPoint(x: 1040, y: 640))
    guard camera.start("window", CGRect(x: 560, y: 100, width: 800, height: 980)) else { return say("no film") }
    click(CGPoint(x: 930, y: 620)); wait(0.8)
    camera.note("typing"); type("dear diary,\n\ntoday i will finish the report.\n"); camera.note("typed")
    // Snow takes four minutes to pile right up, and a visitor comes by when it likes.
    rest(150); camera.note("typing"); type("\nit is snowing on the report.\n"); camera.note("typed")
    rest(105); camera.note("typing"); type("\ntomorrow i will finish the report."); camera.note("typed"); rest(2.5)
    reach(CGPoint(x: f.midX + 90, y: f.minY + 13)); wait(0.6); camera.note("drag")
    post(.leftMouseDown, at); wait(0.18)
    reach(CGPoint(x: at.x - 46, y: at.y + 62), .leftMouseDragged, pace: 0.7); wait(0.12)
    reach(CGPoint(x: at.x + 96, y: at.y - 24), .leftMouseDragged, pace: 0.7); wait(0.15)
    post(.leftMouseUp, at); camera.note("dropped"); rest(6)
    camera.stop(); still("window after")
}

func ground() {
    begin("ground", "forest", [File(name: "todo.txt", days: 0, x: 420, y: 560, text: "1. tidy desktop"), File(name: "birdhouse plans", days: 45, x: 560, y: 600, text: ""), File(name: "camping list.txt", days: 120, x: 300, y: 620, text: "tent")])
    let level = 1080.0 - 30
    // Which side the big tree is on depends on where the icons are.
    guard let tree = [150.0, 1770].first(where: { x in let had = presses("prop"); click(CGPoint(x: x, y: 930)); return until(2) { presses("prop") > had } }) else { still("no tree"); return say("no tree") }
    say("tree at \(tree)"); wait(25)   // until whoever came for what fell has eaten
    let way = tree < 960 ? 1.0 : -1.0
    click(CGPoint(x: tree + way * 175, y: level), .right); wait(6); key(53); wait(1)   // the first menu is slow to open
    post(.mouseMoved, CGPoint(x: tree + way * 420, y: 700))
    guard camera.start("ground", CGRect(x: tree < 960 ? 0 : 1020, y: 300, width: 900, height: 780)) else { return say("no film") }
    rest(1.2)
    for d in [330.0, 250, 415] { reach(CGPoint(x: tree + way * d, y: level + .random(in: -8...8))); wait(0.25); camera.note("plant"); press(); rest(1.2) }
    reach(CGPoint(x: tree + 6, y: 935)); wait(0.3); camera.note("shake"); press(); rest(1.3)
    camera.note("shake"); press(); rest(7)
    reach(CGPoint(x: tree + way * 175, y: level)); wait(0.3); camera.note("right-click"); press(.right)
    let from = at; var feed: CGRect?
    // It opens upwards, away from the edge of the screen.
    until(5) { feed = stride(from: 60.0, to: 280, by: 8).lazy.compactMap { up in under(CGPoint(x: from.x + 40, y: from.y - up)) }.first { (get($0, "AXTitle") as? String)?.hasPrefix("Feed") == true }.map(frame); return feed != nil }
    if let g = feed { wait(0.5); reach(CGPoint(x: g.minX + 60, y: g.midY)); wait(0.35); press(); camera.note("fed \(g)") }
    else { type("Feed"); wait(0.4); key(36); camera.note("fed by keys") }
    rest(11)
    let had = presses("resident")
    for _ in 0..<3 where presses("resident") == had { if let p = standing("animal").first(where: { abs($0.x - tree) < 850 }) { camera.note("animal \(p)"); click(p); wait(0.4) } }
    rest(3.5)
    camera.stop(); still("ground after")
}

/// Not for showing around: whether it moves smoothly, rests while someone works, and wakes up again.
func resting() {
    begin("resting", "snow", [])
    let report = home.appendingPathComponent("report.txt"); try? Data().write(to: report)
    post(.mouseMoved, CGPoint(x: 1040, y: 440)); script("tell application \"Finder\" to activate")
    guard camera.start("resting", CGRect(x: 560, y: 100, width: 800, height: 980)) else { return say("no film") }
    camera.note("desktop"); rest(20)
    run("/usr/bin/open", ["-a", "TextEdit", report.path]); until(10) { front(textEdit) != nil }
    if let w = front(textEdit) { move(w, to: CGRect(x: 730, y: 470, width: 470, height: 330)) }
    camera.note("working"); rest(35)
    script("tell application \"Finder\" to activate"); camera.note("back"); rest(12)
    camera.stop(); still("resting after")
}

/// Nor this: the same snow redrawn 20 and 30 times a second, by turns, with nothing walking about.
func pace() {
    for round in 1...3 { for redraws in round % 2 == 1 ? ["20", "30"] : ["30", "20"] {
        begin("pace \(redraws) \(round)", "snow", [], off: ["residents", "peeks", "run"], with: ["-redraws", redraws])
        post(.mouseMoved, CGPoint(x: 1040, y: 440)); script("tell application \"Finder\" to activate"); wait(2)
        guard camera.start("pace \(redraws) \(round)", CGRect(x: 560, y: 100, width: 800, height: 980)) else { return say("no film") }
        rest(12); camera.stop()
    } }
}

/// An ordinary desktop's worth of files, in columns from the right, as Finder puts them.
func columns(_ all: CGRect) -> [File] {
    let names: [(String, Double, String)] = [("learn guitar", 210, ""), ("sunset.png", 130, ""), ("old receipts", 75, ""), ("my novel.txt", 110, "MY NOVEL\n\nchapter 1\n\n(finish later)"), ("gym plan.txt", 340, mess[0].text), ("todo.txt", 0, "1. tidy desktop"),
                 ("misc", 400, ""), ("slides_final_2.txt", 44, "slides"), ("untitled folder", 160, ""), ("ideas.txt", 58, "app but for frogs"), ("misc 2", 25, ""), ("IMG_0042.png", 95, ""),
                 ("taxes", 300, ""), ("shopping.txt", 16, "a bigger desk"), ("holiday.png", 180, "")]
    return names.enumerated().map { n, f in File(name: f.0, days: f.1, x: all.width - 62 - Double(n / 6) * 112, y: 84 + Double(n % 6) * 112, text: f.2) }
}
func arrange(_ list: [File]) {
    say("Finder: " + script("tell application \"Finder\" to tell icon view options of window of desktop to set {arrangement, icon size, text size} to {not arranged, 64, 12}"))
    put([]); script("tell application \"Finder\"\n" + list.map { "set desktop position of item \"\($0.name)\" of desktop to {\(Int($0.x)), \(Int($0.y))}" }.joined(separator: "\n") + "\nend tell"); wait(2)
}

let quiet = CGPoint(x: 860, y: 430), place = CGRect(x: 90, y: 60, width: 640, height: 620)
/// A laptop's screen with a scenery behind everything, or on the usual wallpaper, once Finder has put the files where they go.
func laptop(_ name: String, _ scenery: String, _ list: [File], behind: Bool = true) {
    let with = ["-background", behind ? "YES" : "NO", "-restless", "YES"]
    begin(name, scenery, list, with: with)
    arrange(list); for f in list { age(desktop.appendingPathComponent(f.name), f.days) }
    run("/usr/bin/killall", ["Kudzu"]); wait(2)
    run("/usr/bin/open", ["--stdout", logFile, "/Applications/Kudzu.app", "--args", "--debug", "-light", "day"] + with); wait(8); nudge()
}
/// Settings at the left, on the Scenery page.
func sceneryPage() -> AXUIElement? {
    guard choose("Settings…"), until(8, { front(kudzu) != nil }), let w = front(kudzu) else { return nil }
    move(w, to: place); wait(0.6)
    if let tab = find(w, { named("Scenery")($0) && ["AXButton", "AXRadioButton"].contains(get($0, "AXRole") as? String ?? "") }) { click(middle(frame(tab))) }
    wait(1); move(w, to: place); post(.mouseMoved, quiet); wait(2)
    return w
}
func shut(_ w: AXUIElement) { if let b = get(w, "AXCloseButton") { click(middle(frame(b as! AXUIElement))); camera.note("closed") } }

/// The same autumn drawn three ways.
func styles() {
    let name = "styles" + (scale() > 1 ? " sharp" : ""), all = CGDisplayBounds(CGMainDisplayID())
    laptop(name, "autumn", columns(all))
    guard let w = sceneryPage(), camera.start(name, all) else { still(name + " no window"); return say("no window or film") }
    camera.note("page \(frame(w))"); rest(5)
    for style in ["Paper Cut", "Pixel"] {
        guard let part = find(w, { named(style)($0) && ["AXButton", "AXRadioButton"].contains(get($0, "AXRole") as? String ?? "") }) else { camera.note("no \(style)"); still(name + " no style"); continue }
        reach(middle(frame(part))); wait(0.4); camera.note("\(style) \(frame(part))"); press(); wait(0.3); reach(quiet); rest(4.5)
    }
    shut(w); reach(quiet); rest(8)
    camera.stop(); still(name + " after")
}

/// A desktop with embarrassing file names, and the picture of it without them.
func share() {
    let name = "share" + (scale() > 1 ? " sharp" : ""), all = CGDisplayBounds(CGMainDisplayID())
    let names = ["unsent texts", "me_crying.png", "old receipts", "sorry v4.txt", "gym plan.txt", "todo.txt", "misc", "resignation_final.txt", "plan b"]
    laptop(name, "jungle", columns(all).enumerated().map { n, f in File(name: n < names.count ? names[n] : f.name, days: f.days, x: f.x, y: f.y, text: f.text) })
    func open() -> AXUIElement? { choose("Share a Picture…") && until(10, { front(kudzu) != nil }) ? front(kudzu) : nil }
    // Once before the film, because the first time is slow.
    guard let first = open() else { still(name + " no window"); return say("no window") }
    wait(2); if let b = get(first, "AXCloseButton") { click(middle(frame(b as! AXUIElement))) }
    wait(1); post(.mouseMoved, quiet); wait(1)
    guard camera.start(name, all) else { return say("no film") }
    rest(1.5); reach(CGPoint(x: 1410, y: 110)); rest(1); camera.note("names"); reach(CGPoint(x: 1424, y: 440)); rest(1.6); reach(CGPoint(x: 1330, y: 220)); rest(1.4)
    camera.note("menu")
    guard let w = open() else { camera.stop(); return say("no window") }
    move(w, to: place); camera.note("window \(frame(w))"); rest(1.2)
    reach(CGPoint(x: 600, y: 180)); rest(3); reach(CGPoint(x: 400, y: 330)); rest(3)
    if let b = find(w, named("Copy", "AXButton")) { reach(middle(frame(b))); wait(0.4); camera.note("copy"); press(); rest(2.5) } else { camera.note("no Copy") }
    camera.note("end"); rest(5)
    camera.stop(); still(name + " after")
}

/// Somebody means to tidy up, passes two files by and opens one.
func one() {
    let name = "one" + (scale() > 1 ? " sharp" : ""), all = CGDisplayBounds(CGMainDisplayID()), list = columns(all)
    laptop(name, "forest", list)
    let diary = home.appendingPathComponent("diary.txt"); try? Data("dear diary".utf8).write(to: diary)
    run("/usr/bin/open", ["-a", "TextEdit", diary.path]); until(10) { front(textEdit) != nil }; wait(1)
    if let w = front(textEdit) { move(w, to: CGRect(x: 660, y: 330, width: 470, height: 270)); wait(0.5); if let b = get(w, "AXCloseButton") { click(middle(frame(b as! AXUIElement))) } }
    script("tell application \"Finder\" to activate"); wait(1); post(.mouseMoved, quiet); wait(1)
    guard camera.start(name, all) else { return say("no film") }
    rest(4)
    for n in [0, 3] { reach(CGPoint(x: list[n].x, y: list[n].y - 4)); camera.note(list[n].name); rest(2.2) }
    reach(CGPoint(x: list[4].x, y: list[4].y - 4)); wait(0.5); camera.note("open"); press(times: 2)
    until(10) { front(textEdit) != nil }; camera.note("opened \(front(textEdit).map(frame) ?? .zero)"); rest(5)
    if let w = front(textEdit) { shut(w) }
    reach(CGPoint(x: 900, y: 560)); rest(1.5)
    let left = standing("relic"); camera.note("relics \(left)"); rest(2)
    if let p = left.first { click(CGPoint(x: p.x + 3, y: p.y + 14)); camera.note("stone clicked"); wait(0.5) }
    reach(CGPoint(x: 900, y: 560)); rest(8)
    camera.stop(); still(name + " after")
}

/// Winter turns into a beach with one click, and the ball gets kicked.
func beach() {
    let name = "beach" + (scale() > 1 ? " sharp" : ""), all = CGDisplayBounds(CGMainDisplayID())
    laptop(name, "snow", columns(all))
    guard let w = sceneryPage() else { still(name + " no window"); return say("no window") }
    guard let card = find(w, named("Summer", "AXButton")), camera.start(name, all) else { still(name + " no card"); return say("no card or film") }
    camera.note("page \(frame(w))"); rest(5)
    reach(middle(frame(card))); wait(0.4); camera.note("Summer"); press(); rest(3.5)
    shut(w); reach(CGPoint(x: 900, y: 640)); rest(0.5)
    /// Where it is this moment. The app only says so when it looks at the folder.
    func ball() -> CGPoint? {
        let f = desktop.appendingPathComponent(".nudge"), lines = { log().components(separatedBy: "\nStanding: ").count }, had = lines()
        if files.fileExists(atPath: f.path) { try? files.removeItem(at: f) } else { try? Data().write(to: f) }
        guard until(2, { lines() > had }), let line = log().components(separatedBy: "\n").last(where: { $0.hasPrefix("Standing: ") }) else { return nil }
        let p = line.components(separatedBy: "ball ").last?.split(whereSeparator: { " ,".contains($0) }).prefix(2).compactMap { Double($0) } ?? []
        return line.contains("ball ") && p.count == 2 ? CGPoint(x: p[0], y: p[1]) : nil
    }
    let speed = (all.width + 1200) / 34, hop = { (x: Double) in abs(sin(x * 0.012)) * 26 }
    var kicks = 0
    for _ in 0..<7 where kicks < 2 {
        guard let p = ball() else { say("no ball"); wait(0.5); continue }
        let seen = Date(), x = p.x + 110, y = p.y + hop(p.x) - hop(x), had = presses("roller")
        if x > all.width - 40 { break }
        reach(CGPoint(x: x, y: y), pace: 0.6)
        wait(max(0, 110 / speed - 0.12 - Date().timeIntervalSince(seen)))
        // The app looks at what's under the pointer when it moves.
        for d in [2.0, 4, 5] { post(.mouseMoved, CGPoint(x: x + d, y: y)); wait(0.04) }
        press()
        if until(0.7, { presses("roller") > had }) { kicks += 1; camera.note("kick \(Int(x)) \(Int(y))"); wait(0.3); reach(CGPoint(x: x + 40, y: y - 170)); rest(2.4) } else { say("missed \(p) at \(Int(x)) \(Int(y))") }
    }
    if let c = standing("animal").filter({ $0.x > 60 && $0.x < 1300 }).max(by: { $0.x < $1.x }) { camera.note("crab \(c)"); click(c); rest(3) }
    reach(quiet); rest(7)
    camera.stop(); still(name + " after")
}

/// Months in seconds: the files get older a few days at a time, until vines join them. Then somebody opens one.
func vines() {
    let name = "vines" + (scale() > 1 ? " sharp" : ""), all = CGDisplayBounds(CGMainDisplayID()), list = columns(all)
    laptop(name, "jungle", list.map { File(name: $0.name, days: 0, x: $0.x, y: $0.y, text: $0.text) })
    /// Not all at the same pace, and the last one is in use.
    let pace = list.enumerated().map { n, f in f.days == 0 ? 0 : [1.2, 0.95, 1.1, 0.85, 1.25, 1, 1.15, 0.8, 1.05, 0.9][n % 10] }
    let f = desktop.appendingPathComponent(".nudge"), looks = { log().components(separatedBy: "\nStanding: ").count }
    guard camera.start(name, all) else { return say("no film") }
    camera.note("day 0"); rest(3)
    for day in [6.0, 10, 14, 18, 22, 26, 30, 34, 38, 42, 46, 50, 54, 58, 62, 66, 70, 74, 80, 90, 100, 115, 130] {
        let start = Date(), had = looks()
        for (file, k) in zip(list, pace) where k > 0 { age(desktop.appendingPathComponent(file.name), day * k) }
        if files.fileExists(atPath: f.path) { try? files.removeItem(at: f) } else { try? Data().write(to: f) }
        until(2) { looks() > had }; camera.note("day \(Int(day))"); wait(max(0, 0.42 - Date().timeIntervalSince(start)))
    }
    camera.note("grown"); rest(4)
    reach(CGPoint(x: list[4].x, y: list[4].y - 4)); wait(0.5); camera.note("open"); press(times: 2)
    until(10) { front(textEdit) != nil }; camera.note("opened \(front(textEdit).map(frame) ?? .zero)"); rest(6)
    if let w = front(textEdit) { shut(w) }
    reach(quiet); rest(7)
    camera.stop(); still(name + " after")
}

/// The whole of a laptop's screen, from an ordinary desktop to a scenic one. film.sh gives it a small screen,
/// large icons and a Dock with the app in it.
func whole() {
    let name = "desktop" + (scale() > 1 ? " sharp" : ""), all = CGDisplayBounds(CGMainDisplayID())
    let list = columns(all)
    let plan = list[4], quiet = CGPoint(x: 760, y: 470)
    // Once before the film, because everything is slow the first time.
    begin(name, "jungle", list)
    arrange(list)
    func menu() { if let k = app(kudzu), let bar = get(k, "AXExtrasMenuBar"), let top = (get(bar as! AXUIElement, "AXChildren") as? [AXUIElement])?.first { click(middle(frame(top))); wait(4); key(53); wait(1) } }
    menu(); still(name + " warm")
    run("/usr/bin/killall", ["Kudzu"]); wait(2)
    for f in list { age(desktop.appendingPathComponent(f.name), f.days) }
    run("/usr/bin/defaults", ["write", kudzu, "light", "day"])   // nobody can add arguments in the Dock
    let diary = home.appendingPathComponent("diary.txt"); try? Data("dear diary,\n\ntoday i will tidy my desktop.\n".utf8).write(to: diary)
    run("/usr/bin/open", ["-a", "TextEdit", diary.path]); until(10) { front(textEdit) != nil }; wait(1)
    if let w = front(textEdit) { move(w, to: CGRect(x: 90, y: 90, width: 470, height: 270)) }
    wait(1); post(.mouseMoved, quiet)
    guard let dock = app("com.apple.dock"), let tile = find(dock, named("Kudzu", "AXDockItem")) else { still(name + " no tile"); return say("not in the Dock") }
    guard camera.start(name, all) else { return say("no film") }
    rest(2.5)
    reach(middle(frame(tile))); wait(0.4); camera.note("on"); press()
    until(10) { app(kudzu) != nil }; camera.note("running")
    wait(0.5); reach(quiet); rest(7)
    reach(CGPoint(x: plan.x, y: plan.y - 4)); wait(0.5); camera.note("open"); press(times: 2)
    let before = front(textEdit).map(frame); until(10) { front(textEdit).map(frame) != before }; camera.note("opened \(front(textEdit).map(frame) ?? .zero)")
    rest(5)
    if let w = front(textEdit), let b = get(w, "AXCloseButton") { click(middle(frame(b as! AXUIElement))); camera.note("closed the plan"); rest(1.5) }
    camera.note("menu"); if !choose("Settings…") { camera.note("no Settings in the menu") }
    until(8) { front(kudzu) != nil }
    guard let w = front(kudzu) else { camera.stop(); return say("no window") }
    move(w, to: CGRect(x: 90, y: 60, width: 640, height: 620)); wait(0.6)
    if let tab = find(w, { named("Scenery")($0) && ["AXButton", "AXRadioButton"].contains(get($0, "AXRole") as? String ?? "") }) { click(middle(frame(tab))) }
    wait(1); move(w, to: CGRect(x: 90, y: 60, width: 640, height: 620)); rest(1); camera.note("page \(frame(w))")
    for name in ["Winter", "Ocean", "Autumn"] {
        if let card = find(w, named(name, "AXButton")) { reach(middle(frame(card))); wait(0.25); camera.note(name); press(); rest(4) } else { camera.note("no " + name) }
    }
    // Its switch is on the same line, at the right.
    var line: AXUIElement?, boxes: [AXUIElement] = []
    _ = find(w) { e in
        if ["AXCheckBox", "AXSwitch"].contains(get(e, "AXRole") as? String ?? "") { boxes.append(e) }
        if line == nil, ["AXTitle", "AXValue", "AXDescription"].contains(where: { (get(e, $0) as? String)?.contains("Scenic background") ?? false }) { line = e }
        return false
    }
    if let line, let box = boxes.min(by: { abs(frame($0).midY - frame(line).midY) < abs(frame($1).midY - frame(line).midY) }) {
        let f = frame(box); reach(CGPoint(x: f.maxX - 14, y: f.midY)); wait(0.3); camera.note("scenic \(f)"); press(); rest(4)
    } else { camera.note("no switch") }
    if let b = get(w, "AXCloseButton") { click(middle(frame(b as! AXUIElement))); camera.note("closed") }
    reach(quiet); rest(8)
    camera.stop(); still(name + " after")
}

// MARK: Go

let display = CGMainDisplayID()
let modes = CGDisplayCopyAllDisplayModes(display, [kCGDisplayShowDuplicateLowResolutionModes: true] as CFDictionary) as? [CGDisplayMode] ?? []
say("Display \(CGDisplayBounds(display)), modes " + Set(modes.map { "\($0.width)x\($0.height)@\($0.pixelWidth / max(1, $0.width))" }).sorted().joined(separator: " "))
say("Accessibility \(AXIsProcessTrusted()), screen recording \(CGPreflightScreenCaptureAccess())")
/// Sharper, if this Mac can and still keeps up; otherwise as large as it goes.
func trial() -> Double {
    guard camera.start("trial", CGRect(x: 0, y: 0, width: 1920, height: 1080)) else { return 0 }
    for i in 0..<6 { reach(CGPoint(x: i % 2 == 0 ? 1500 : 400, y: 300 + Double(i) * 90)) }
    let rate = Double(camera.frames) / max(0.1, camera.last); camera.stop()
    say(String(format: "Trial at %.0fx: %.0f frames a second", scale(), rate)); return rate
}
let laptops = ["desktop": whole, "beach": beach, "styles": styles, "share": share, "one": one, "vines": vines]
if wanted.count == 1, let film = laptops[wanted[0]] {
    // The picture every new Mac has.
    do { try NSWorkspace.shared.setDesktopImageURL(URL(fileURLWithPath: "/System/Library/CoreServices/DefaultDesktop.heic"), for: NSScreen.main!) } catch { say("Wallpaper: \(error)") }
    if ProcessInfo.processInfo.environment["SHARP"] == "2", scale() == 1, let two = modes.first(where: { $0.width == Int(CGDisplayBounds(display).width) && $0.pixelWidth == $0.width * 2 }) { say("Sharper: \(CGDisplaySetDisplayMode(display, two, nil).rawValue)"); wait(4) }
    wait(3); say("Scale \(scale())"); film(); exit(0)
}
hangPicture(); wait(2)
let plain = modes.first { $0.width == 1920 && $0.height == 1080 && $0.pixelWidth == 1920 }, sharp = modes.first { $0.width == 1920 && $0.height == 1080 && $0.pixelWidth == 3840 }
if let sharp { CGDisplaySetDisplayMode(display, sharp, nil); wait(4); if trial() < 25, let plain { CGDisplaySetDisplayMode(display, plain, nil); wait(4) } }
else if let plain { CGDisplaySetDisplayMode(display, plain, nil); wait(3) }
if scale() == 1 { _ = trial() }
for (name, film) in [("opening", opening), ("scenery", scenery), ("window", window), ("ground", ground)] where wanted.isEmpty || wanted.contains(name) { film() }
if wanted.contains("resting") { resting() }
if wanted.contains("pace") { pace() }
