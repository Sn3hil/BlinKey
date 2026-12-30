import Foundation

/// Whether now is a good moment to blink.
public enum Moment: String, Sendable {
    case good, typing, away

    public static let typingPause = 2.0
    public static let awayAfter = 300.0

    public init(sinceKeyPress: Double, sinceAnyInput: Double) {
        if sinceAnyInput >= Self.awayAfter {
            self = .away
        } else if sinceKeyPress < Self.typingPause {
            self = .typing
        } else {
            self = .good
        }
    }
}

/// Spots a double-tap of Caps Lock from its on/off state.
public struct DoubleTapDetector {
    private var wasOn: Bool?
    private var lastChange: Double?
    /// Generous, because macOS ignores very quick presses that turn Caps Lock on.
    public static let window = 1.0

    public init() {}

    /// Returns true on the second tap. Typing between the taps means Caps Lock was used for real.
    public mutating func update(isOn: Bool, at now: Double, sinceKeyPress: Double) -> Bool {
        defer { wasOn = isOn }
        guard let wasOn, wasOn != isOn else { return false }
        if let first = lastChange, now - first <= Self.window, sinceKeyPress > now - first {
            lastChange = nil
            return true
        }
        lastChange = now
        return false
    }
}
