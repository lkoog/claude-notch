import AppKit
import NotchCore

// `ClaudeNotch --dump` prints what the app sees and exits (handy for debugging data sources).
if CommandLine.arguments.contains("--dump") {
    for s in SessionReader.load() {
        print("\(s.activity.rawValue)\t\(s.projectName)\t\(s.entrypoint)\t\(s.lastActivity)")
    }
    let u = UsageReader().refresh(cap: AppSettings.defaultCap)
    print("usage: \(u.tokens) tokens (+\(u.cacheReadTokens) cache reads), window \(String(describing: u.windowStart)) -> reset \(String(describing: u.resetAt)), est. \(Int(u.fraction * 100))%")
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
        model = NotchModel(cap: { MainActor.assumeIsolated { settings.cap } })
        panel = NotchPanelController(rootView: PillView(model: model, settings: settings))
        panel.userWantsVisible = settings.showPill
        menu = StatusMenu(settings: settings) { [weak self] in
            guard let self else { return }
            panel.userWantsVisible = settings.showPill
            model.refreshAll()                  // re-apply a changed cap right away
        }
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
