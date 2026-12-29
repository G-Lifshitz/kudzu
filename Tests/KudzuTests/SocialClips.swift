import AppKit
import AVFoundation
import XCTest
@testable import Kudzu

/// Makes short upright videos from the app's own art, on a made-up desktop:
/// KUDZU_CLIPS=folder swift test --filter SocialClips
/// They're silent. Words stay clear of the edges, where the apps put their buttons.
final class SocialClips: XCTestCase {
    static let w = 540.0, h = 960.0, scale = 2.0, fps = 30.0, floor = 190.0

    /// One scenery with a few folders in it.
    final class Stage {
        struct Folder { let name: String, x: Double, y: Double, size: Double }
        let scene: Scene, folders: [Folder], back: Backdrop
        private let icon: CGImage, shape: IconShape
        private var still: CGImage?, plants: [String: CGImage] = [:], strides: [PerchPainter.Pose: CGImage] = [:]

        init(_ scene: Scene, _ folders: [Folder]) throws {
            self.scene = scene; self.folders = folders
            let small = try XCTUnwrap(Brush(size: 64, scale: 2)); BackdropPainter.folder(small)
            shape = try XCTUnwrap(IconShape(XCTUnwrap(small.image)))
            let big = try XCTUnwrap(Brush(size: 64, scale: 8)); BackdropPainter.folder(big)
            icon = try XCTUnwrap(big.image)
            back = Backdrop(scene, .botanical, size: CGSize(width: w, height: h), floor: floor, pixelsPerPoint: scale, effects: Effects.all.subtracting([.residents]))
            back.show([]) { $0 }
            let b = try XCTUnwrap(Brush(width: w, height: h, scale: scale))
            BackdropPainter.sky(b, scene, width: w, height: h)
            b.isolated { b.ctx.translateBy(x: 0, y: h); b.ctx.scaleBy(x: 1, y: -1); back.back.render(in: b.ctx) }
            still = b.image
        }

        func draw(_ b: Brush, _ t: Double, days: [Int], moments: [Int: PlantPainter.Moment] = [:]) {
            if let still { b.draw(still, x: 0, y: 0, width: w, height: h) }
            files(b, days: days, moments: moments)
            for (n, d) in BackdropPainter.drifts(scene, .botanical).enumerated() {
                guard let p = d.picture else { continue }
                var r = SeededRandom(UInt32(5 + n))
                for _ in 0..<max(3, Int(d.rate * w / 1000 * h / d.speed)) {
                    let x = r.next(0, w), y = (r.next(0, h) + d.speed * t).truncatingRemainder(dividingBy: h)
                    b.isolated { b.ctx.setAlpha(d.alpha); b.draw(p, x: x + sin(t + x) * 8, y: scene == .ocean ? h - y : y, size: d.size * 1.4) }
                }
            }
        }

        /// Only the folders and what grows on them.
        func files(_ b: Brush, days: [Int], moments: [Int: PlantPainter.Moment] = [:]) {
            for (i, f) in folders.enumerated() {
                let z = f.size / 64, x = f.x - f.size / 2, moment = moments[i] ?? .still
                b.draw(icon, x: x, y: f.y, size: f.size)
                if let art = plant(i, days[i], moment, z) { b.draw(art, x: x - PlantPainter.padding * z, y: f.y - PlantPainter.padding * z, size: PlantPainter.box * z) }
                SocialClips.words(b, f.name, f.x, f.y + f.size * 1.02, 25, .semibold)
            }
        }

        private func plant(_ i: Int, _ days: Int, _ moment: PlantPainter.Moment, _ z: Double) -> CGImage? {
            func make() -> CGImage? { PlantPainter.image(Plant(seed: UInt32(40 + i), shape: shape), days: days, style: .botanical, scene: scene, scale: z * scale, moment: moment) }
            guard case .still = moment else { return make() }
            let key = "\(i) \(days)"
            if plants[key] == nil { plants[key] = make() }
            return plants[key]
        }

        /// The animal, walking along the ground.
        func walk(_ b: Brush, x: Double, gone: Double, size z: Double = 1.7) {
            let g = PerchPainter.gait(scene), n = gone / (g.stride * z), pose = PerchPainter.pose(scene, strides: n), part = n - n.rounded(.down)
            if strides[pose] == nil { strides[pose] = PerchPainter.runner(scene, pose, style: .botanical, scale: z * scale) }
            let s = PerchPainter.runnerSize, y = h - back.surface(clamp(x, 0, w)) + 14 - sin(part * .pi) * g.hop * z
            if let a = strides[pose] { b.draw(a, x: x - s.width * z / 2, y: y - s.height * z, width: s.width * z, height: s.height * z) }
        }

        /// What an old file leaves, `q` of the way out of the ground.
        func relic(_ b: Brush, days: Int, x: Double, _ q: Double, size z: Double) {
            guard q > 0, let a = RelicPainter.picture(Relic.Rank(days: days), scene, seed: 12, style: .botanical, scale: z * scale) else { return }
            let s = RelicPainter.size, base = h - back.surface(x) + 18, tall = s.height * z
            b.isolated {
                b.ctx.clip(to: CGRect(x: 0, y: 0, width: w, height: base))
                b.draw(a, x: x - s.width * z / 2, y: base - tall * easeOut(q), width: s.width * z, height: tall)
            }
        }
    }

    // MARK: Drawing

    static func words(_ b: Brush, _ s: String, _ x: Double, _ y: Double, _ size: Double, _ weight: NSFont.Weight = .heavy, alpha: Double = 1) {
        let shade = NSShadow(); shade.shadowColor = NSColor.black.withAlphaComponent(0.6); shade.shadowBlurRadius = 7; shade.shadowOffset = NSSize(width: 0, height: -2)
        let middle = NSMutableParagraphStyle(); middle.alignment = .center
        let t = NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: NSColor.white.withAlphaComponent(alpha), .shadow: shade, .paragraphStyle: middle])
        NSGraphicsContext.saveGraphicsState(); defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(cgContext: b.ctx, flipped: true)
        t.draw(with: NSRect(x: x - 220, y: y, width: 440, height: 300), options: [.usesLineFragmentOrigin])
    }
    static func hook(_ b: Brush, _ s: String) { words(b, s, w / 2, 150, 36) }

    static func pointer(_ b: Brush, _ x: Double, _ y: Double, pressed: Bool = false) {
        let k = pressed ? 2.2 : 2.6
        let arrow = shape { p in for (i, q) in [(0.0, 0.0), (0, 17), (4, 13.4), (6.8, 19.6), (9.6, 18.4), (6.8, 12.4), (12, 12)].enumerated() { p.begin(i == 0, pt(x + q.0 * k, y + q.1 * k)) }; p.closeSubpath() }
        b.shadow(true, blur: 4, drop: 2, alpha: 0.5); b.stroke(arrow, .hex(0xFFFFFF), 4); b.shadow(false); b.fill(arrow, .hex(0x111111))
    }

    static func card(_ b: Brush, _ q: Double, _ icon: CGImage, _ line: String) {
        guard q > 0 else { return }
        let a = clamp(q * 3)
        b.fill(CGPath(rect: CGRect(x: 0, y: 0, width: w, height: h), transform: nil), .rgb(14, 32, 24, 0.86 * a))
        let s = 190 * popOut(clamp(q * 2))
        if s > 1 { b.draw(icon, x: w / 2 - s / 2, y: 400 - s / 2, size: s) }
        words(b, "Kudzu", w / 2, 515, 58, alpha: a); words(b, line, w / 2, 592, 27, .semibold, alpha: a)
    }

    static func glide(_ t: Double, _ from: CGPoint, _ to: CGPoint) -> CGPoint { let q = clamp(t), e = q * q * (3 - 2 * q); return pt(from.x + (to.x - from.x) * e, from.y + (to.y - from.y) * e) }

    // MARK: Files

    func film(_ name: String, _ seconds: Double, _ body: (Brush, Double) -> Void) throws {
        guard let folder = ProcessInfo.processInfo.environment["KUDZU_CLIPS"] else { throw XCTSkip("no KUDZU_CLIPS") }
        let url = URL(fileURLWithPath: folder).appendingPathComponent(name + ".mp4")
        try? FileManager.default.removeItem(at: url)
        let writer = try AVAssetWriter(outputURL: url, fileType: .mp4), wide = Int(Self.w * Self.scale), high = Int(Self.h * Self.scale)
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [AVVideoCodecKey: AVVideoCodecType.h264, AVVideoWidthKey: wide, AVVideoHeightKey: high,
                                                                           AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 9_000_000]])
        let frames = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: [kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA, kCVPixelBufferWidthKey as String: wide, kCVPixelBufferHeightKey as String: high])
        writer.add(input); XCTAssertTrue(writer.startWriting()); writer.startSession(atSourceTime: .zero)
        for i in 0..<Int(seconds * Self.fps) {
            try autoreleasepool {
                let b = try XCTUnwrap(Brush(width: Self.w, height: Self.h, scale: Self.scale))
                body(b, Double(i) / Self.fps)
                while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
                var made: CVPixelBuffer?
                CVPixelBufferPoolCreatePixelBuffer(nil, try XCTUnwrap(frames.pixelBufferPool), &made)
                let buffer = try XCTUnwrap(made)
                CVPixelBufferLockBaseAddress(buffer, []); defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
                let ctx = try XCTUnwrap(CGContext(data: CVPixelBufferGetBaseAddress(buffer), width: wide, height: high, bitsPerComponent: 8, bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
                                                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue))
                ctx.draw(try XCTUnwrap(b.image), in: CGRect(x: 0, y: 0, width: wide, height: high))
                XCTAssertTrue(frames.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(i), timescale: CMTimeScale(Self.fps))))
            }
        }
        input.markAsFinished()
        let done = expectation(description: "written")
        writer.finishWriting { done.fulfill() }
        wait(for: [done], timeout: 30)
        XCTAssertEqual(writer.status, .completed)
    }

    func appIcon() throws -> CGImage {
        let url = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../assets/icon.png")
        return try XCTUnwrap(NSImage(contentsOf: url)?.cgImage(forProposedRect: nil, context: nil, hints: nil))
    }

    // MARK: Clips

    func testTheFolder() throws {
        let s = try Stage(.jungle, [.init(name: "Learn Guitar", x: 270, y: 360, size: 250)]), icon = try appIcon()
        try film("1 the folder", 13) { b, t in
            let opened = t - 8.2, q = opened / 2.4
            s.draw(b, t, days: [opened > 2.4 ? 0 : t < 0.9 ? 200 : t < 1.1 ? 0 : min(200, Int((t - 1.1) / 3.4 * 200))], moments: opened > 0 && q < 1 ? [0: .bloom(t: q, squirrel: true)] : t > 5 && t < 6.8 ? [0: .peek(t: (t - 5) / 1.8)] : [:])
            Self.hook(b, t < 4.6 ? "I haven't opened\nthis folder since summer" : t < 8.2 ? "so my Mac let\nthe jungle have it" : "sorry")
            if t > 6.8 { let p = Self.glide((t - 6.8) / 1.1, pt(480, 800), pt(285, 480)); Self.pointer(b, p.x, p.y, pressed: opened > -0.1 && opened < 0.25) }
            Self.card(b, (t - 11) / 1, icon, "Free for Mac")
        }
    }

    func testNewYear() throws {
        let names = ["Old Invoices", "My Novel", "gym plan"], s = try Stage(.snow, names.enumerated().map { .init(name: $1, x: [150, 390, 270][$0], y: [300, 300, 505][$0], size: 150) }), icon = try appIcon()
        let opens = [3.0, 5.0]
        try film("2 new year", 13.5) { b, t in
            var days = [240, 160, 340], moments: [Int: PlantPainter.Moment] = [:]
            for (i, at) in opens.enumerated() where t > at { let q = (t - at) / 1.8; if q < 1 { moments[i] = .bloom(t: q, squirrel: i == 0) } else { days[i] = 0 } }
            s.draw(b, t, days: days, moments: moments)
            Self.hook(b, t < 7 ? "New year.\nTime to tidy my desktop." : t < 9 ? "" : "not that one")
            let stops: [(Double, CGPoint)] = [(1.6, pt(500, 820)), (2.9, pt(165, 385)), (3.7, pt(165, 385)), (4.9, pt(405, 385)), (6, pt(405, 385)), (7.4, pt(285, 590)), (8.9, pt(285, 590)), (9.7, pt(490, 700)), (99, pt(490, 700))]
            if t > 1.2, let n = stops.firstIndex(where: { $0.0 > t }) {
                let from = stops[max(0, n - 1)], to = stops[n], p = n == 0 ? to.1 : Self.glide((t - from.0) / (to.0 - from.0), from.1, to.1)
                Self.pointer(b, p.x, p.y, pressed: opens.contains { t > $0 - 0.05 && t < $0 + 0.25 })
            }
            Self.card(b, (t - 11.5) / 1, icon, "Free for Mac")
        }
    }

    func testWhichOne() throws {
        let list: [(Scene, String)] = [(.jungle, "1. Jungle"), (.desert, "2. Desert"), (.ocean, "3. Ocean"), (.snow, "4. Winter"), (.forest, "5. Forest"), (.autumn, "6. Autumn")]
        let all = try list.map { try Stage($0.0, [.init(name: "Misc", x: 270, y: 360, size: 250)]) }, icon = try appIcon(), each = 1.8
        try film("4 which one", each * 6 + 3.2) { b, t in
            let i = min(5, Int(t / each)), s = all[i], part = t - Double(i) * each
            s.draw(b, t, days: [Int(clamp(part / 0.9) * 200)])
            s.walk(b, x: 560 - part * 190, gone: part * 190)
            Self.hook(b, t < each * 6 ? "Which one is\nyour desktop?" : "Tell me the number")
            if t < each * 6 { Self.words(b, list[i].1, Self.w / 2, 668, 34) }
            Self.card(b, (t - each * 6 - 1.4) / 1, icon, "Free for Mac")
        }
    }

    func testWhatIsLeft() throws {
        let s = try Stage(.desert, [.init(name: "Taxes 2019", x: 270, y: 330, size: 230)]), icon = try appIcon()
        try film("6 what's left", 14) { b, t in
            let opened = t - 4.6, q = opened / 2.2, day = min(340, Int(clamp((t - 0.5) / 2.9) * 340))
            s.draw(b, t, days: [q > 1 ? 0 : t < 0.5 ? 340 : day], moments: opened > 0 && q < 1 ? [0: .bloom(t: q, squirrel: false)] : [:])
            s.relic(b, days: 340, x: 270, (t - 6.4) / 1.8, size: 2.3)
            Self.hook(b, t < 4.6 ? "Untouched for \(t < 0.5 ? 340 : day) days.\nWatch what it leaves" : t < 8.4 ? "" : t < 11.6 ? "Everything old\nleaves something behind" : "")
            if t > 3.4, t < 7 { let p = Self.glide((t - 3.4) / 1, pt(480, 820), pt(285, 440)); Self.pointer(b, p.x, p.y, pressed: opened > -0.1 && opened < 0.25) }
            Self.card(b, (t - 11.8) / 1, icon, "Free for Mac")
        }
    }
}
