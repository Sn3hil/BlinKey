import BlinKeyCore
import Foundation

/// Follows the badge counts that apps set through the UserNotifications framework. Catalyst apps
/// such as WhatsApp do this, and their counts never reach Launch Services, so BadgeReader can't see them.
/// Reads only the matching system log lines, which hold an app id and a number. macOS lets
/// administrator accounts read the log without asking.
@MainActor
final class BadgeLogWatcher {
    private(set) var counts: [String: Int] = [:]
    /// False until counts from before launch are known. Until then, old messages would look new.
    private(set) var isCaughtUp = false
    var onChange: () -> Void = {}

    private var stream: Process?
    private var isStopped = false
    private static let filter = [
        "--style", "compact", "--predicate",
        #"subsystem == "com.apple.UserNotifications" AND category == "Connections" AND eventMessage CONTAINS "Setting badge ""#,
    ]

    func start() {
        follow()
        catchUp()
    }

    func stop() {
        isStopped = true
        stream?.terminate()
    }

    func forget(_ bundleID: String) { counts[bundleID] = nil }

    private func follow() {
        guard !isStopped else { return }
        stream = run(["stream"] + Self.filter) { [weak self] line in
            self?.counts[line.bundleID] = line.count
            self?.onChange()
        } onExit: { [weak self] in
            // The log service can restart, so try again after a moment.
            DispatchQueue.main.asyncAfter(deadline: .now() + 5) {
                MainActor.assumeIsolated { self?.follow() }
            }
        }
    }

    /// Finds counts set before BlinKey started. Anything seen live in the meantime is newer.
    private func catchUp() {
        var past: [String: Int] = [:]
        let process = run(["show", "--last", "12h"] + Self.filter) { past[$0.bundleID] = $0.count } onExit: { [weak self] in
            guard let self else { return }
            counts.merge(past) { live, _ in live }
            isCaughtUp = true
            onChange()
        }
        if process == nil { isCaughtUp = true }
    }

    private func run(_ arguments: [String], onLine: @escaping @MainActor (BadgeLogLine) -> Void,
                     onExit: @escaping @MainActor () -> Void) -> Process? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/log")
        process.arguments = arguments
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do { try process.run() } catch { return nil }
        let handle = pipe.fileHandleForReading
        Thread.detachNewThread {
            var buffer = Data()
            while case let chunk = handle.availableData, !chunk.isEmpty {
                buffer.append(chunk)
                while let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
                    let text = String(decoding: buffer[buffer.startIndex..<end], as: UTF8.self)
                    buffer.removeSubrange(buffer.startIndex...end)
                    if let line = BadgeLogLine(text) {
                        DispatchQueue.main.async { MainActor.assumeIsolated { onLine(line) } }
                    }
                }
            }
            DispatchQueue.main.async { MainActor.assumeIsolated { onExit() } }
        }
        return process
    }
}
