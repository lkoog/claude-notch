import AppKit
import NotchCore

// `ClaudeNotch --dump` prints the diagnostics report and exits (same as the menu's "Diagnostics…").
if CommandLine.arguments.contains("--dump") {
    print(Diagnostics.report())
    exit(0)
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    var settings: AppSettings!
    var model: NotchModel!
    var panel: NotchPanelController!
    var menu: StatusMenu!

    func applicationDidFinishLaunching(_ notification: Notification) {
        let settings = AppSettings()
        self.settings = settings
        model = NotchModel(settings: settings)
        panel = NotchPanelController(rootView: PillView(model: model, settings: settings))
        panel.userWantsVisible = settings.showPill
        LoginItem.enableOnFirstLaunch()
        menu = StatusMenu(settings: settings, diagnostics: { [weak self] in self?.diagnosticsExtra() ?? [] }) { [weak self] in
            guard let self else { return }
            panel.userWantsVisible = settings.showPill
            model.refreshAll()                  // re-apply a changed cap right away
        }
    }

    /// App-side state for the diagnostics report (what the pill shows right now and why).
    func diagnosticsExtra() -> [String] {
        let v = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "dev"
        return [
            "version \(v), app at \(Bundle.main.bundlePath)",
            "launch at login: \(LoginItem.statusText)",
            "Claude desktop app running: \(panel.claudeIsRunning ? "yes" : "no") · show pill: \(settings.showPill ? "on" : "off")",
            "pill shows: \(model.runningCount) sessions, \(model.usage.tokens) tokens of cap \(model.usage.cap) (~\(Int(model.usage.fraction * 100))%)",
            "cap: manual \(settings.cap), auto \(settings.autoCap ? "on" : "off"), learned \(settings.calibratedCap.map(String.init) ?? "–"), used \(settings.effectiveCap)",
        ]
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
