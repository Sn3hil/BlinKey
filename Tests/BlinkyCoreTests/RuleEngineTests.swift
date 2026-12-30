import Testing
@testable import BlinkyCore

private let app = "net.whatsapp.WhatsApp"

@Test func untilReadBlinksWhileBadged() {
    let rule = Rule(bundleID: app, appName: "WhatsApp")
    var engine = RuleEngine()
    engine.update(badges: [app: "2"], rules: [rule])
    for _ in 0..<5 { #expect(engine.next(from: [rule])?.id == rule.id) }
    engine.update(badges: [:], rules: [rule])
    #expect(engine.next(from: [rule]) == nil)
}

@Test func roundsPlayOncePerNewMessage() {
    let rule = Rule(bundleID: app, appName: "WhatsApp", stopMode: .rounds, rounds: 2)
    var engine = RuleEngine()
    // Unread messages from before launch are not new.
    engine.update(badges: [app: "1"], rules: [rule])
    #expect(engine.next(from: [rule]) == nil)
    engine.update(badges: [app: "2"], rules: [rule])
    #expect(engine.next(from: [rule]) != nil)
    #expect(engine.next(from: [rule]) != nil)
    #expect(engine.next(from: [rule]) == nil)
    // Same count, or a lower one, is not a new message.
    engine.update(badges: [app: "2"], rules: [rule])
    engine.update(badges: [app: "1"], rules: [rule])
    #expect(engine.next(from: [rule]) == nil)
    engine.update(badges: [app: "2"], rules: [rule])
    #expect(engine.next(from: [rule]) != nil)
    // Reading the message stops the remaining rounds.
    engine.update(badges: [:], rules: [rule])
    #expect(engine.next(from: [rule]) == nil)
}

@Test func disabledRuleStaysDark() {
    let rule = Rule(bundleID: app, appName: "WhatsApp", isEnabled: false)
    var engine = RuleEngine()
    engine.update(badges: [app: "1"], rules: [rule])
    #expect(engine.next(from: [rule]) == nil)
}

@Test func activeRulesTakeTurns() {
    let a = Rule(bundleID: "a", appName: "A"), b = Rule(bundleID: "b", appName: "B"), c = Rule(bundleID: "c", appName: "C")
    var engine = RuleEngine()
    engine.update(badges: ["a": "1", "c": "•"], rules: [a, b, c])
    let order = (0..<4).compactMap { _ in engine.next(from: [a, b, c])?.appName }
    #expect(order == ["A", "C", "A", "C"])
}

@Test func nonNumericBadges() {
    #expect(RuleEngine.isNewer("•", than: nil))
    #expect(!RuleEngine.isNewer("•", than: "•"))
    #expect(RuleEngine.isNewer("1", than: "•"))
    #expect(RuleEngine.isNewer("10", than: "9"))
}

@Test func parsesBadgeLogLines() {
    let prefix = "2026-12-30 18:10:56.638 Df WhatsApp[37697:227d47] [com.apple.UserNotifications:Connections] [net.whatsapp.WhatsApp] "
    #expect(BadgeLogLine(prefix + "Setting badge number to 2")?.count == 2)
    #expect(BadgeLogLine(prefix + "Setting badge count to 0")?.count == 0)
    #expect(BadgeLogLine(prefix + "Setting badge count to 13")?.bundleID == app)
    #expect(BadgeLogLine(prefix + "Set badge number [ hasCompletionHandler: 0 hasError: 0 ]") == nil)
    #expect(BadgeLogLine("Timestamp               Ty Process[PID:TID]") == nil)
}
