import AppKit

/// Reads the Dock badge of running apps from Launch Services, the same data `lsappinfo` shows.
/// macOS has no public API for another app's notifications; this needs no user permission.
struct BadgeReader {
    private typealias CopyItem = @convention(c) (Int32, CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CreateASN = @convention(c) (CFAllocator?, pid_t) -> Unmanaged<CFTypeRef>?
    private static let currentSession: Int32 = -2

    private let copyItem: CopyItem?
    private let createASN: CreateASN?

    init() {
        let path = "/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/LaunchServices"
        let handle = dlopen(path, RTLD_NOW)
        copyItem = dlsym(handle, "_LSCopyApplicationInformationItem").map { unsafeBitCast($0, to: CopyItem.self) }
        createASN = dlsym(handle, "_LSASNCreateWithPid").map { unsafeBitCast($0, to: CreateASN.self) }
    }

    var isAvailable: Bool { copyItem != nil && createASN != nil }

    func badge(for bundleID: String) -> String? {
        guard let copyItem, let createASN else { return nil }
        for app in NSRunningApplication.runningApplications(withBundleIdentifier: bundleID) {
            guard let asn = createASN(nil, app.processIdentifier)?.takeRetainedValue(),
                  let status = copyItem(Self.currentSession, asn, "StatusLabel" as CFString)?.takeRetainedValue() as? [String: Any],
                  let label = status["label"] as? String,
                  // Launch Services stores a cleared badge as this literal text.
                  !label.isEmpty, label != "<null>"
            else { continue }
            return label
        }
        return nil
    }
}
