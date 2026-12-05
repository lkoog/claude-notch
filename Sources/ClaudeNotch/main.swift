import AppKit
import NotchCore

// `ClaudeNotch --dump` prints what the app sees and exits (handy for debugging data sources).
if CommandLine.arguments.contains("--dump") {
    for s in SessionReader.load() {
        print("\(s.activity.rawValue)\t\(s.projectName)\t\(s.entrypoint)\t\(s.lastActivity)")
    }
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.run()
