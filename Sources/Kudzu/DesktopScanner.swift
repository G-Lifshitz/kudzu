import Foundation
import CoreServices
import UniformTypeIdentifiers

/// How overgrown a file is, based on how long it has been ignored.
enum Stage: Int, Comparable, CaseIterable {
    case fresh = 0, dust, moss, jungle

    static let dustAfter: TimeInterval = 7 * 86_400
    static let mossAfter: TimeInterval = 30 * 86_400
    static let jungleAfter: TimeInterval = 90 * 86_400

    init(idle: TimeInterval) {
        switch idle {
        case ..<Stage.dustAfter: self = .fresh
        case ..<Stage.mossAfter: self = .dust
        case ..<Stage.jungleAfter: self = .moss
        default: self = .jungle
        }
    }

    static func < (a: Stage, b: Stage) -> Bool { a.rawValue < b.rawValue }
}

struct DesktopFile {
    let name: String
    let type: UTType?
    let isScreenshot: Bool
    let lastTouched: Date
    let daysIgnored: Int
    /// The age is only for show, see `demoAges`.
    var madeUp = false

    var stage: Stage { Stage(idle: Double(daysIgnored) * 86_400) }

    /// The overgrown files that are gone or fresh now. One that only got another name is neither,
    /// and one with a made-up age wasn't really old, so being fresh now says nothing.
    static func dealtWith(before: [String: DesktopFile], now: [String: DesktopFile]) -> Set<String> {
        var new = now.values.filter { before[$0.name] == nil && $0.stage > .fresh }, done = Set<String>()
        for old in before.values where old.stage > .fresh && now[old.name].map({ $0.stage == .fresh && !old.madeUp }) ?? true {
            if now[old.name] == nil, let i = new.firstIndex(where: { $0.lastTouched == old.lastTouched }) { new.remove(at: i) } else { done.insert(old.name) }
        }
        return done
    }
}

/// Reads ~/Desktop and works out how long each item has been ignored.
/// Read-only: never modifies anything.
final class DesktopScanner {
    let desktopURL: URL

    /// When true, ages are made up from the file name so every stage shows up
    /// even on a tidy desktop.
    var demoAges = false

    /// When we saw each file being opened. macOS doesn't record this for web links
    /// and some other items. Kept in our preferences, not on the files.
    private var openedAt: [String: Date]
    /// The number the disk knows each of those files by, which a new name doesn't change.
    private var openedIDs: [String: Int]
    private let defaults: UserDefaults
    private static let openedKey = "openedAt", idsKey = "openedIDs"

    init(folder: URL = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0], defaults: UserDefaults = .standard) {
        desktopURL = folder
        self.defaults = defaults
        openedAt = defaults.dictionary(forKey: Self.openedKey) as? [String: Date] ?? [:]
        openedIDs = defaults.dictionary(forKey: Self.idsKey) as? [String: Int] ?? [:]
    }

    func recordOpened(_ name: String, at date: Date = Date()) {
        openedAt[name] = date
        openedIDs[name] = fileID(name)
        saveOpened()
    }

    private func saveOpened() { defaults.set(openedAt, forKey: Self.openedKey); defaults.set(openedIDs, forKey: Self.idsKey) }

    private func fileID(_ name: String) -> Int? {
        let known = try? FileManager.default.attributesOfItem(atPath: desktopURL.appendingPathComponent(name).path)
        return (known?[.systemFileNumber] as? NSNumber)?.intValue
    }

    /// Matches what's remembered to what's there now: renamed files keep their date, and files that
    /// left are forgotten, so a later one with the same name starts clean.
    private func updateOpened(_ names: Set<String>) {
        let datesBefore = openedAt, idsBefore = openedIDs, left = openedAt.keys.filter { !names.contains($0) }
        if left.contains(where: { openedIDs[$0] != nil }) {
            let new = names.filter { openedAt[$0] == nil }
            let byID = Dictionary(new.compactMap { name in fileID(name).map { ($0, name) } }) { a, _ in a }
            for old in left { if let name = openedIDs[old].flatMap({ byID[$0] }) { openedAt[name] = openedAt[old] } }
        }
        for old in left { openedAt[old] = nil }
        // Some apps save by putting a new file in the old one's place, and earlier versions kept only names.
        openedIDs = Dictionary(uniqueKeysWithValues: openedAt.keys.compactMap { name in fileID(name).map { (name, $0) } })
        if openedAt != datesBefore || openedIDs != idsBefore { saveOpened() }
    }

    private let keys: Set<URLResourceKey> = [
        .contentModificationDateKey, .addedToDirectoryDateKey, .creationDateKey, .contentTypeKey,
    ]

    /// nil if the folder can't be read, which must not look like "all files gone".
    func scan(now: Date = Date()) -> [String: DesktopFile]? {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: desktopURL, includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles]
        ) else { return nil }

        updateOpened(Set(urls.map(\.lastPathComponent)))
        var result: [String: DesktopFile] = [:]
        for url in urls {
            let name = url.lastPathComponent
            let values = try? url.resourceValues(forKeys: keys)
            let metadata = MDItemCreateWithURL(nil, url as CFURL)
            let touched = max(lastTouched(values, metadata), openedAt[name] ?? .distantPast)
            let days = demoAges
                ? [14, 46, 100, 130][Int(stableHash(name) % 4)]
                : max(0, Int(now.timeIntervalSince(touched) / 86_400))
            let isScreenshot = metadata.flatMap {
                MDItemCopyAttribute($0, "kMDItemIsScreenCapture" as CFString) as? Bool
            } ?? false
            result[name] = DesktopFile(
                name: name, type: values?.contentType, isScreenshot: isScreenshot,
                lastTouched: touched, daysIgnored: days, madeUp: demoAges)
        }
        return result
    }

    /// The most recent of: modified, added to the Desktop, last opened.
    /// Access time is ignored on purpose: Quick Look and Spotlight bump it.
    private func lastTouched(_ values: URLResourceValues?, _ metadata: MDItem?) -> Date {
        let used = metadata.flatMap { MDItemCopyAttribute($0, kMDItemLastUsedDate) as? Date }
        return [values?.contentModificationDate, values?.addedToDirectoryDate, values?.creationDate, used]
            .compactMap { $0 }.max() ?? Date()
    }

}

/// Unlike `hashValue`, the same on every launch.
func stableHash(_ s: String) -> UInt32 {
    s.utf8.reduce(UInt32(5381)) { ($0 &<< 5) &+ $0 &+ UInt32($1) }
}
