import AppKit
import NotchCore

// `ClaudeNotch --dump` prints what the app sees and exits (handy for debugging data sources).
if CommandLine.arguments.contains("--dump") {
    for s in SessionReader.load() {
        print("\(s.activity.rawValue)\t\(s.projectName)\t\(s.entrypoint)\t\(s.lastActivity)")
    }
    let u = UsageReader().refresh(cap: 1_000_000)
    print("usage: \(u.tokens) tokens (+\(u.cacheReadTokens) cache reads), window \(String(describing: u.windowStart)) -> reset \(String(describing: u.resetAt)), est. \(Int(u.fraction * 100))% of 1M")
    exit(0)
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory)
app.run()
