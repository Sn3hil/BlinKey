import SwiftUI

@main
struct BlinKeyApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(model: delegate.model, openWindow: delegate.showWindow)
        } label: {
            MenuIcon(model: delegate.model)
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()
    private var window: NSWindow?
    private var signals: [DispatchSourceSignal] = []

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Give the light back to macOS even when BlinKey is stopped from a terminal.
        for number in [SIGTERM, SIGINT] {
            signal(number, SIG_IGN)
            let source = DispatchSource.makeSignalSource(signal: number, queue: .main)
            source.setEventHandler { NSApp.terminate(nil) }
            source.resume()
            signals.append(source)
        }
        if model.isFirstLaunch { showWindow() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) { model.shutDown() }

    func showWindow() {
        if window == nil {
            let new = NSWindow(contentViewController: NSHostingController(rootView: RulesView(model: model)))
            new.title = "BlinKey"
            new.styleMask = [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView]
            new.setContentSize(NSSize(width: 720, height: 540))
            new.isReleasedWhenClosed = false
            new.center()
            window = new
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

private struct MenuIcon: View {
    @ObservedObject var model: AppModel

    var body: some View {
        Image(systemName: model.isLit ? "capslock.fill" : "capslock")
            .accessibilityLabel("BlinKey")
    }
}

private struct MenuContent: View {
    @ObservedObject var model: AppModel
    let openWindow: () -> Void

    var body: some View {
        ForEach(model.rules.filter(\.isEnabled)) { rule in
            Text("\(rule.appName): \(model.status(of: rule))")
        }
        Divider()
        Button("Shh Until Something New (Double-Tap Caps Lock)", action: model.hush).disabled(!model.canHush)
        Toggle("Pause Blinking", isOn: $model.isPaused)
        Button("Edit Rules…", action: openWindow)
        Toggle("Open at Login", isOn: Binding(get: { model.launchAtLogin }, set: model.setLaunchAtLogin))
        Divider()
        Button("Quit BlinKey") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }
}
