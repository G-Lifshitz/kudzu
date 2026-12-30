import QuartzCore

/// How often macOS redraws what never stops moving. Without a say in it, one falling
/// leaf has the whole desktop put together again 60 or 120 times a second.
enum Pace {
    /// Enough for things that drift, and it goes evenly into 60 and 120 Hz. We tried 20: on a 60 Hz display the
    /// steps came at uneven moments, and snow fell in little jerks.
    // For testing: open … --args -redraws 60. 0 leaves it to macOS.
    static let calm = UserDefaults.standard.object(forKey: "redraws") == nil ? 30.0 : UserDefaults.standard.double(forKey: "redraws")
}

extension CAAnimation {
    /// For anything slow that goes on and on, or happens all the time.
    func slowly(_ redraws: Double = Pace.calm) {
        guard redraws > 0 else { return }
        let r = Float(redraws)
        preferredFrameRateRange = CAFrameRateRange(minimum: min(r, 10), maximum: r, preferred: r)
    }
}
