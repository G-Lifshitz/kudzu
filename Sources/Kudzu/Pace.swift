import QuartzCore

/// How often macOS redraws what never stops moving. Without a say in it, one falling
/// leaf has the whole desktop put together again 60 or 120 times a second.
enum Pace {
    /// For what walks and rolls.
    static let calm = wanted ?? 30.0
    /// Enough for what floats: even the fastest flake moves no more than three and a half points at a time.
    static let floating = wanted ?? 20.0
    // For testing: open … --args -redraws 60. 0 leaves it to macOS.
    private static let wanted = UserDefaults.standard.object(forKey: "redraws") == nil ? nil : UserDefaults.standard.double(forKey: "redraws")
}

extension CAAnimation {
    /// For anything slow that goes on and on, or happens all the time.
    func slowly(_ redraws: Double = Pace.calm) {
        guard redraws > 0 else { return }
        let r = Float(redraws)
        preferredFrameRateRange = CAFrameRateRange(minimum: min(r, 10), maximum: r, preferred: r)
    }
}
