import Foundation

/// A line macOS logs when an app sets its badge through the UserNotifications framework, such as
/// "… [com.apple.UserNotifications:Connections] [net.whatsapp.WhatsApp] Setting badge number to 2".
public struct BadgeLogLine: Equatable, Sendable {
    public let bundleID: String
    public let count: Int

    public init?(_ line: String) {
        let pattern = #/\[com\.apple\.UserNotifications:Connections\] \[([^\]]+)\] Setting badge (?:count|number) to (\d+)\s*$/#
        guard let match = line.firstMatch(of: pattern), let count = Int(match.2) else { return nil }
        bundleID = String(match.1)
        self.count = count
    }
}
