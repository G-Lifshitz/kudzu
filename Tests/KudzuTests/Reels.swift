import AppKit
import XCTest
@testable import Kudzu

/// All three Games sceneries, to cut between.
private final class Channels {
    enum Show { case bomb, dog, rising, plants, mower }
    private let site: LiveStage, blocks: LiveStage, lawn: LiveStage
    private let mark: Double, bang: Double, door: Double, house: Double, far: Double
    private var now: Show?, number = 0

    init() throws {
        site = try LiveStage(.bombsite, width: 900, zoom: 2.2); blocks = try LiveStage(.blocks, width: 700, zoom: 1.8); lawn = try LiveStage(.lawn, width: 760, zoom: 1.75)
        let shootout = try XCTUnwrap(site.back.game as? Shootout), watch = try XCTUnwrap(lawn.back.game as? LawnWatch)
        mark = Double(shootout.covers[2].position.x) + 62
        bang = 0.2 + (mark - 24 - shootout.fighters[1].x) / 150 + 1.3 + 9
        door = Double(try XCTUnwrap(blocks.back.props.first).1.position.x)
        house = Double(try XCTUnwrap(watch.mower).position.x); far = Double(watch.graves[0].position.x)
    }

    /// `t` seconds into the good part of it. The bomb goes off after 1.3.
    func draw(_ b: Brush, _ show: Show, _ t: Double) {
        if show != now { now = show; number += 1 }
        switch show {
        case .bomb:
            site.play("bomb", number) { abs($0 - self.bang - 4.6) < 0.01 }
            site.draw(b, bang - 1.3 + t, middle: mark - 14)
        case .dog:
            let at = 3.7 + t, middle = SocialClips.slide(at, at: 5.69, for: 1.2, door + 130, door + 84)
            blocks.play("seenOff", number); blocks.draw(b, at, middle: middle)
            blocks.dog(b, at, stop: door + 199, there: 4.95, middle: middle)
        case .rising: lawn.play("horde", number); lawn.draw(b, 2.6 + t, middle: min(far - 40, 760 - SocialClips.w / 2 / 1.75))
        case .plants: lawn.play("horde", number); lawn.draw(b, 8.8 + t, middle: house + 196)
        case .mower: lawn.play("mow", number); lawn.draw(b, 9.4 + t, middle: SocialClips.slide(t, at: 0.7, for: 1.3, house + 110, house + 230))
        }
    }
}

/// Reels: something dull in a window, and what's going on behind it.
/// KUDZU_CLIPS=folder swift test --filter SocialClips
extension SocialClips {
    /// Big words that come one after another, or all at once for the first picture. `t` is how long they've been there.
    private static func say(_ b: Brush, _ line: String, _ t: Double, whole: Bool = false) {
        let shade = NSShadow(); shade.shadowColor = NSColor.black.withAlphaComponent(0.75); shade.shadowBlurRadius = 8; shade.shadowOffset = NSSize(width: 0, height: -2)
        let middle = NSMutableParagraphStyle(); middle.alignment = .center
        let all = NSMutableAttributedString(string: line, attributes: [.font: NSFont.systemFont(ofSize: 41, weight: .black), .foregroundColor: NSColor.white, .shadow: shade, .paragraphStyle: middle])
        var at = 0, seen = 0
        for word in line.split(whereSeparator: { $0 == " " || $0 == "\n" }) {
            let long = (String(word) as NSString).length
            if !whole, seen >= 2 + Int(t / 0.13) { all.setAttributes([.font: NSFont.systemFont(ofSize: 41, weight: .black), .foregroundColor: NSColor.clear, .paragraphStyle: middle], range: NSRange(location: at, length: long)) }
            at += long + 1; seen += 1
        }
        text(b) { all.draw(with: NSRect(x: 20, y: 128, width: w - 40, height: 170), options: [.usesLineFragmentOrigin]) }
    }

    private static func text(_ b: Brush, _ body: () -> Void) {
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: b.ctx, flipped: true)
        body()
    }

    /// A made-up window with some work in it.
    private static func window(_ b: Brush, _ title: String, _ words: String, caret: Bool, y: Double = 312, height: Double = 242) {
        let frame = CGRect(x: 48, y: y, width: w - 96, height: height), round = CGPath(roundedRect: frame, cornerWidth: 14, cornerHeight: 14, transform: nil)
        b.shadow(true, blur: 18, drop: 8, alpha: 0.45); b.fill(round, .hex(0xFBFBFA)); b.shadow(false)
        b.isolated { b.ctx.addPath(round); b.ctx.clip(); b.fill(CGPath(rect: CGRect(x: frame.minX, y: y, width: frame.width, height: 38), transform: nil), .hex(0xE6E6E4)) }
        for (i, c) in [UInt32(0xFF5F57), 0xFEBC2E, 0x28C840].enumerated() { b.circle(frame.minX + 22 + Double(i) * 20, y + 19, 6, .hex(c)) }
        let middle = NSMutableParagraphStyle(); middle.alignment = .center
        text(b) {
            (title as NSString).draw(in: NSRect(x: frame.minX + 80, y: y + 9, width: frame.width - 160, height: 24), withAttributes: [.font: NSFont.systemFont(ofSize: 16, weight: .semibold), .foregroundColor: NSColor(white: 0.3, alpha: 1), .paragraphStyle: middle])
            ((words + (caret ? "|" : "")) as NSString).draw(in: NSRect(x: frame.minX + 24, y: y + 56, width: frame.width - 48, height: height - 66), withAttributes: [.font: NSFont.systemFont(ofSize: 23), .foregroundColor: NSColor(white: 0.13, alpha: 1)])
        }
    }

    private static func typed(_ s: String, _ t: Double, speed: Double = 13) -> String { String(s.prefix(max(0, Int(t * speed)))) }
    private static func blink(_ t: Double) -> Bool { t.truncatingRemainder(dividingBy: 1) < 0.55 }

    private func reels() throws { try XCTSkipIf(ProcessInfo.processInfo.environment["KUDZU_CLIPS"] == nil, "no KUDZU_CLIPS") }

    /// KUDZU_WISH says something else in the second line.
    func testSomethingBetter() throws {
        try reels()
        let wish = ProcessInfo.processInfo.environment["KUDZU_WISH"] ?? "do u ever wish u had\ngameplay in the back\nof the screen?"
        let tv = try Channels(), icon = try appIcon(), report = "Quarterly report\n\nThis quarter we "
        try film("10 something better", 13.2) { b, t in
            if t < 4.0 {
                b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: Self.w, height: Self.h), transform: nil), [(0, .hex(0x6B7178)), (1, .hex(0x4B5056))], from: .zero, to: pt(0, Self.h))
                if t > 1.7 {
                    let a = clamp((t - 2.4) * 4), box = CGPath(roundedRect: CGRect(x: 48, y: 580, width: Self.w - 96, height: 210), cornerWidth: 14, cornerHeight: 14, transform: nil)
                    b.isolated { b.ctx.setAlpha(a); b.ctx.setLineDash(phase: 0, lengths: [12, 9]); b.stroke(box, .rgb(255, 255, 255, 0.7), 3) }
                    Self.words(b, "gameplay goes here", Self.w / 2, 668, 25, .semibold, alpha: a)
                }
            } else if t < 6.6 { tv.draw(b, .bomb, t - 4.0) } else if t < 8.8 { tv.draw(b, .dog, t - 6.6) } else { tv.draw(b, .mower, t - 8.8) }
            Self.window(b, "Quarterly report", report, caret: Self.blink(t))
            if t < 1.7 { Self.say(b, "adhd getting\nin your way?", t, whole: true) }
            else if t < 4.0 { Self.say(b, wish, t - 1.7) }
            else if t < 6.6 { Self.say(b, "we made\nsomething better", t - 4.0) }
            else if t < 8.8 { Self.say(b, "it lives on your\nMac desktop", t - 6.6) }
            else { Self.say(b, "right behind\nyour work", t - 8.8) }
            Self.card(b, (t - 11.1) / 1, icon, "Free for Mac")
        }
    }
    func testOneEmail() throws {
        try reels()
        let tv = try Channels(), icon = try appIcon(), start = "Hi team,\n\nJust checking in on the "
        try film("11 one email", 14) { b, t in
            if t < 3 { tv.draw(b, .rising, t) } else if t < 6.6 { tv.draw(b, .plants, t - 3) } else { tv.draw(b, .mower, t - 6.6) }
            // Starts well, stops when they climb out, and goes on with what's on its mind.
            let mail = t < 6.9 ? Self.typed(start, t + 0.7) : start + Self.typed("zombies.\n\nBest,\nme", t - 6.9, speed: 9)
            Self.window(b, "New message", mail, caret: Self.blink(t))
            if t < 3 { Self.say(b, "all i had to do\nwas send one email", t, whole: true) }
            else if t < 6.6 { Self.say(b, "me watching plants\nfight the neighbours", t - 3) }
            else if t < 9.6 { Self.say(b, "ok focus", t - 6.6) }
            else { Self.say(b, "sent it anyway", t - 9.6) }
            Self.card(b, (t - 11.8) / 1, icon, "Free for Mac")
        }
    }

    func testInsteadOfWorking() throws {
        try reels()
        let tv = try Channels(), icon = try appIcon()
        let list: [(Channels.Show, Double, String)] = [(.bomb, 0, "things i watched\ninstead of working"), (.bomb, 1.9, "3. a bomb nobody\ndefused"), (.dog, 4, "2. a dog doing\nsecurity"), (.mower, 7.4, "1. a mower with\nno brakes")]
        try film("12 instead of working", 13) { b, t in
            guard let i = list.lastIndex(where: { $0.1 <= t }) else { return }
            let from = i < 2 ? 0 : list[i].1
            tv.draw(b, list[i].0, i < 2 ? t - 0.9 : t - from)
            Self.window(b, "To do", "☐  work\n☐  the other work\n☐  the work from last week", caret: false, height: 170)
            Self.say(b, list[i].2, t - list[i].1, whole: i == 0)
            Self.card(b, (t - 10.7) / 1, icon, "Free for Mac")
        }
    }
}
