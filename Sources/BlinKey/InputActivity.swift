import CoreGraphics

/// Reads how recently the keyboard and mouse were used, and whether Caps Lock is on.
/// It never sees which keys are pressed, so macOS needs no permission for it.
enum InputActivity {
    private static let inputs: [CGEventType] = [
        .keyDown, .flagsChanged, .mouseMoved, .leftMouseDown, .rightMouseDown, .leftMouseDragged, .scrollWheel,
    ]

    static var sinceKeyPress: Double { since(.keyDown) }
    static var sinceAnyInput: Double { inputs.map(since).min() ?? 0 }
    static var isCapsLockOn: Bool { CGEventSource.flagsState(.hidSystemState).contains(.maskAlphaShift) }

    private static func since(_ type: CGEventType) -> Double {
        CGEventSource.secondsSinceLastEventType(.hidSystemState, eventType: type)
    }
}
