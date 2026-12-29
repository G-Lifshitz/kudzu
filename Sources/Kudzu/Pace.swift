import QuartzCore

/// How often macOS redraws what never stops moving. Without a say in it, one falling
/// leaf has the whole desktop put together again 60 or 120 times a second.
enum Pace {
    /// Enough for things that drift: even the fastest moves two points at a time.
    static let calm = 30.0
    // For testing: open … --args -redraws 60. 0 leaves it to macOS.
    static let redraws = UserDefaults.standard.object(forKey: "redraws") == nil ? calm : UserDefaults.standard.double(forKey: "redraws")
}

extension CAAnimation {
    /// For anything slow that goes on and on, or happens all the time.
    func slowly(_ redraws: Double = Pace.redraws) {
        guard redraws > 0 else { return }
        let r = Float(redraws)
        preferredFrameRateRange = CAFrameRateRange(minimum: min(r, 10), maximum: r, preferred: r)
    }
}
