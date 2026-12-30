import Foundation

/// Decides which rules should be blinking, given the Dock badges of the watched apps.
public struct RuleEngine {
    private var badges: [String: String] = [:]
    private var seen: Set<String> = []
    private var remaining: [UUID: Int] = [:]
    private var lastPlayed: UUID?

    public init() {}

    /// Feed in the current badges. An app that is missing has no badge.
    public mutating func update(badges new: [String: String], rules: [Rule]) {
        for rule in rules {
            let label = new[rule.bundleID]
            if label == nil {
                remaining[rule.id] = nil
            } else if seen.contains(rule.bundleID), Self.isNewer(label, than: badges[rule.bundleID]) {
                remaining[rule.id] = rule.rounds
            }
        }
        badges = new
        seen = Set(rules.map(\.bundleID))
        let ids = Set(rules.map(\.id))
        remaining = remaining.filter { ids.contains($0.key) }
    }

    public func isActive(_ rule: Rule) -> Bool {
        guard rule.isEnabled, badges[rule.bundleID] != nil else { return false }
        switch rule.stopMode {
        case .untilRead: return true
        case .rounds: return (remaining[rule.id] ?? 0) > 0
        }
    }

    /// Picks the next rule to play. Active rules take turns.
    public mutating func next(from rules: [Rule]) -> Rule? {
        let start = rules.firstIndex { $0.id == lastPlayed }.map { $0 + 1 } ?? 0
        let ordered = rules[start...] + rules[..<start]
        guard let rule = ordered.first(where: isActive) else { return nil }
        lastPlayed = rule.id
        if let left = remaining[rule.id] { remaining[rule.id] = max(0, left - 1) }
        return rule
    }

    /// A count that went up is new. So is any change to or from a non-numeric badge such as "•".
    static func isNewer(_ label: String?, than old: String?) -> Bool {
        guard let label else { return false }
        guard let old else { return true }
        if let a = Int(label), let b = Int(old) { return a > b }
        return label != old
    }
}
