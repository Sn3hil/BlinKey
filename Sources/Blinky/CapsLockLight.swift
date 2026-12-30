import Foundation
import IOKit.hidsystem
import os

/// Controls the Caps Lock light through the macOS keyboard filter's "HIDCapsLockLED" property.
/// This changes only the light, never the Caps Lock state, and needs no user permission.
///
/// The public "simple" event system client may not set this property, so this uses the private
/// IOHIDEventSystemClientCreateWithType. That rules out the Mac App Store.
final class CapsLockLight {
    enum State: String {
        case on = "On"
        case off = "Off"
        /// macOS drives the light from the real Caps Lock state.
        case automatic = "Auto"
    }

    private typealias CreateClient = @convention(c) (CFAllocator?, Int32, CFDictionary?) -> Unmanaged<IOHIDEventSystemClient>?
    private static let monitorClientType: Int32 = 1

    /// Watch with: log stream --level debug --predicate 'subsystem == "local.blinky.app"'
    private let log = Logger(subsystem: "local.blinky.app", category: "light")
    private var client: IOHIDEventSystemClient?
    private var keyboards: [IOHIDServiceClient] = []

    init() { reconnect() }

    var isAvailable: Bool { !keyboards.isEmpty }

    /// Finds the keyboard again, for example after sleep.
    func reconnect() {
        let rtldDefault = UnsafeMutableRawPointer(bitPattern: -2)
        guard let symbol = dlsym(rtldDefault, "IOHIDEventSystemClientCreateWithType") else { return }
        let create = unsafeBitCast(symbol, to: CreateClient.self)
        client = create(kCFAllocatorDefault, Self.monitorClientType, nil)?.takeRetainedValue()
        guard let client else { keyboards = []; return }
        let all = (IOHIDEventSystemClientCopyServices(client) as? [IOHIDServiceClient] ?? [])
            .filter { IOHIDServiceClientConformsTo($0, 1, 6) != 0 } // Generic Desktop / Keyboard
        let builtIn = all.filter { (IOHIDServiceClientCopyProperty($0, "Built-In" as CFString) as? NSNumber)?.boolValue == true }
        keyboards = builtIn.isEmpty ? all : builtIn
    }

    @discardableResult
    func set(_ state: State) -> Bool {
        if apply(state) { return true }
        reconnect()
        return apply(state)
    }

    private func apply(_ state: State) -> Bool {
        let results = keyboards.map {
            IOHIDServiceClientSetProperty($0, "HIDCapsLockLED" as CFString, state.rawValue as CFString)
        }
        let worked = results.contains(true)
        log.debug("light \(state.rawValue, privacy: .public) \(worked ? "ok" : "failed", privacy: .public)")
        return worked
    }
}
