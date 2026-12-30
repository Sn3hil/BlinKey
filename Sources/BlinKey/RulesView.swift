import BlinKeyCore
import SwiftUI
import UniformTypeIdentifiers

struct RulesView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        NavigationSplitView {
            List(selection: $model.selection) {
                ForEach(model.rules) { rule in
                    RuleRow(rule: rule, status: model.status(of: rule), isActive: model.isActive(rule)).tag(rule.id)
                }
            }
            .navigationSplitViewColumnWidth(min: 200, ideal: 220)
            .onDeleteCommand(perform: deleteSelected)
            .toolbar {
                AddRuleMenu(existing: Set(model.rules.map(\.bundleID)), add: add)
            }
        } detail: {
            if let index = model.rules.firstIndex(where: { $0.id == model.selection }) {
                RuleEditor(rule: binding(for: model.rules[index]), model: model, delete: deleteSelected)
            } else {
                ContentUnavailableView("No rule selected", systemImage: "capslock",
                                       description: Text("Add an app with the + button, then choose how the light should blink."))
            }
        }
        .frame(minWidth: 640, minHeight: 460)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if let problem = model.problem {
                Label(problem, systemImage: "exclamationmark.triangle")
                    .padding(10).frame(maxWidth: .infinity).background(.bar)
            }
        }
        .onAppear { model.selection = model.selection ?? model.rules.first?.id }
        .alert("Something went wrong", isPresented: Binding(get: { model.errorMessage != nil }, set: { if !$0 { model.errorMessage = nil } })) {
        } message: { Text(model.errorMessage ?? "") }
    }

    /// Looks the rule up by id, so a view that outlives a deleted rule can't index out of range.
    private func binding(for rule: Rule) -> Binding<Rule> {
        Binding(
            get: { model.rules.first { $0.id == rule.id } ?? rule },
            set: { new in
                if let index = model.rules.firstIndex(where: { $0.id == rule.id }) { model.rules[index] = new }
            })
    }

    private func add(bundleID: String, name: String) {
        if let existing = model.rules.first(where: { $0.bundleID == bundleID }) {
            model.selection = existing.id
            return
        }
        let rule = Rule(bundleID: bundleID, appName: name)
        model.rules.append(rule)
        model.selection = rule.id
    }

    private func deleteSelected() {
        guard let index = model.rules.firstIndex(where: { $0.id == model.selection }) else { return }
        model.rules.remove(at: index)
        model.selection = model.rules.isEmpty ? nil : model.rules[min(index, model.rules.count - 1)].id
    }
}

private struct AppIcon: View {
    let bundleID: String

    var body: some View {
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable()
        } else {
            Image(systemName: "app.dashed").resizable()
        }
    }
}

private struct RuleRow: View {
    let rule: Rule
    let status: String
    let isActive: Bool

    var body: some View {
        HStack {
            AppIcon(bundleID: rule.bundleID).frame(width: 28, height: 28)
            VStack(alignment: .leading) {
                Text(rule.appName)
                Text(status).font(.caption).foregroundStyle(.secondary)
            }
            Spacer()
            if isActive {
                Circle().fill(.green).frame(width: 7, height: 7).accessibilityLabel("Blinking")
            }
        }
        .opacity(rule.isEnabled ? 1 : 0.5)
    }
}

private struct AddRuleMenu: View {
    let existing: Set<String>
    let add: (String, String) -> Void

    var body: some View {
        Menu {
            ForEach(candidates, id: \.bundleIdentifier) { app in
                Button(app.localizedName ?? app.bundleIdentifier!) {
                    add(app.bundleIdentifier!, app.localizedName ?? app.bundleIdentifier!)
                }
            }
            Divider()
            Button("Choose Another App…", action: choose)
        } label: {
            Label("Add App", systemImage: "plus")
        }
        .help("Add an app to watch")
    }

    private var candidates: [NSRunningApplication] {
        NSWorkspace.shared.runningApplications
            .filter { $0.activationPolicy == .regular && $0.bundleIdentifier.map { !existing.contains($0) } == true }
            .sorted { ($0.localizedName ?? "").localizedCaseInsensitiveCompare($1.localizedName ?? "") == .orderedAscending }
    }

    private func choose() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.application]
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.prompt = "Add"
        guard panel.runModal() == .OK, let url = panel.url, let id = Bundle(url: url)?.bundleIdentifier else { return }
        add(id, FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: ""))
    }
}

private struct RuleEditor: View {
    @Binding var rule: Rule
    @ObservedObject var model: AppModel
    let delete: () -> Void

    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    AppIcon(bundleID: rule.bundleID).frame(width: 40, height: 40)
                    VStack(alignment: .leading) {
                        Text(rule.appName).font(.title2.bold())
                        Text(model.status(of: rule)).foregroundStyle(.secondary)
                    }
                    Spacer()
                    KeyPreview(isLit: model.isLit)
                    Toggle("Enabled", isOn: $rule.isEnabled).labelsHidden().toggleStyle(.switch)
                }
            }
            Section("Pattern") {
                Stepper(value: $rule.pattern.blinks, in: 1...10) {
                    LabeledContent("Blinks", value: "\(rule.pattern.blinks)")
                }
                slider("Light on", value: $rule.pattern.onTime, in: 0.05...1, step: 0.05)
                slider("Light off", value: $rule.pattern.offTime, in: 0.05...1, step: 0.05)
                slider("Pause before repeating", value: $rule.pattern.pause, in: 0.5...30, step: 0.5)
                Button("Try It on the Keyboard") { model.preview(rule.pattern) }
            }
            Section {
                Picker("Keep blinking", selection: $rule.stopMode) {
                    Text("Less and less until I read it").tag(StopMode.fading)
                    Text("Steadily until I read it").tag(StopMode.untilRead)
                    Text("A set number of times").tag(StopMode.rounds)
                }
                if rule.stopMode == .rounds {
                    Stepper(value: $rule.rounds, in: 1...50) {
                        LabeledContent("Repeats per notification", value: "\(rule.rounds)")
                    }
                }
            } footer: {
                Text("BlinKey watches \(rule.appName)'s unread count, the number on its Dock icon. \(rule.appName) must be open.\n\nDouble-tap Caps Lock to quiet the light until something new arrives.")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Button("Delete Rule", role: .destructive, action: delete)
        }
        .formStyle(.grouped)
    }

    private func slider(_ title: String, value: Binding<Double>, in range: ClosedRange<Double>, step: Double) -> some View {
        LabeledContent(title) {
            HStack {
                // Snapping by hand avoids the tick marks SwiftUI draws for a stepped slider.
                Slider(value: Binding(get: { value.wrappedValue },
                                      set: { value.wrappedValue = ($0 / step).rounded() * step }), in: range)
                    .accessibilityLabel(title)
                Text("\(value.wrappedValue.formatted(.number.precision(.fractionLength(step < 0.1 ? 2 : 1)))) s")
                    .monospacedDigit().frame(width: 52, alignment: .trailing)
            }
            .frame(width: 240)
        }
    }
}

/// A small Caps Lock key whose light mirrors the real one while BlinKey is blinking it.
private struct KeyPreview: View {
    let isLit: Bool

    var body: some View {
        RoundedRectangle(cornerRadius: 6)
            .fill(Color(white: 0.13))
            .frame(width: 66, height: 36)
            .overlay(alignment: .topLeading) {
                Circle().fill(isLit ? Color.green : Color(white: 0.3))
                    .shadow(color: isLit ? .green : .clear, radius: 4)
                    .frame(width: 5, height: 5).padding(6)
            }
            .overlay(alignment: .bottomLeading) {
                Text("caps lock").font(.system(size: 9)).foregroundStyle(.white).padding(5)
            }
            .accessibilityHidden(true)
    }
}
