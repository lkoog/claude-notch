import AppKit
import NotchCore
import ServiceManagement

/// Menu-bar item with the settings: show/hide pill, usage cap, launch at login.
@MainActor
final class StatusMenu: NSObject, NSMenuDelegate {
    private let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let settings: AppSettings
    private let onChange: () -> Void
    private let diagnosticsExtra: () -> [String]
    private let capPresets = [250_000, 500_000, 1_000_000, 2_000_000, 5_000_000]

    init(settings: AppSettings, diagnostics: @escaping () -> [String], onChange: @escaping () -> Void) {
        self.settings = settings
        self.diagnosticsExtra = diagnostics
        self.onChange = onChange
        super.init()
        item.button?.image = NSImage(systemSymbolName: "capsule.fill", accessibilityDescription: "Claude Notch")
        let menu = NSMenu()
        menu.delegate = self            // rebuilt on open so checkmarks are always current
        item.menu = menu
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        add(menu, "Show pill", #selector(toggleShow), on: settings.showPill)

        add(menu, "Auto cap from Claude app reading", #selector(toggleAutoCap), on: settings.autoCap)
        let capTitle = settings.usingCalibratedCap
            ? "Usage cap: \(Format.tokens(settings.effectiveCap)) (auto), manual: \(Format.tokens(settings.cap))"
            : "Usage cap (estimate): \(Format.tokens(settings.cap)) tokens"
        let capItem = NSMenuItem(title: capTitle, action: nil, keyEquivalent: "")
        let sub = NSMenu()
        for p in capPresets {
            let i = add(sub, Format.tokens(p), #selector(setCap(_:)), on: settings.cap == p)
            i.tag = p
        }
        sub.addItem(.separator())
        add(sub, "Custom…", #selector(customCap), on: !capPresets.contains(settings.cap))
        capItem.submenu = sub
        menu.addItem(capItem)

        let status = SMAppService.mainApp.status
        add(menu, status == .requiresApproval ? "Launch at login (approve in System Settings)" : "Launch at login",
            #selector(toggleLogin), on: status == .enabled)
        menu.addItem(.separator())
        add(menu, "Diagnostics…", #selector(showDiagnostics), on: false)
        menu.addItem(NSMenuItem(title: "Quit Claude Notch", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
    }

    @discardableResult
    private func add(_ menu: NSMenu, _ title: String, _ sel: Selector, on: Bool) -> NSMenuItem {
        let i = NSMenuItem(title: title, action: sel, keyEquivalent: "")
        i.target = self
        i.state = on ? .on : .off
        menu.addItem(i)
        return i
    }

    /// Writes the report to ~/Library/Logs/ClaudeNotch/diagnostics.txt and opens it.
    @objc private func showDiagnostics() {
        let dir = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Logs/ClaudeNotch")
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let file = dir.appendingPathComponent("diagnostics.txt")
        try? Diagnostics.report(extra: diagnosticsExtra()).write(to: file, atomically: true, encoding: .utf8)
        NSWorkspace.shared.open(file)
    }

    @objc private func toggleAutoCap() { settings.autoCap.toggle(); onChange() }
    @objc private func toggleShow() { settings.showPill.toggle(); onChange() }
    @objc private func setCap(_ sender: NSMenuItem) { settings.cap = sender.tag; settings.autoCap = false; onChange() }

    @objc private func customCap() {
        let alert = NSAlert()
        alert.messageText = "Usage cap"
        alert.informativeText = "Tokens per 5h window (input + output + cache writes) that count as 100%. Anthropic doesn't publish this number, so pick one that matches when you usually hit your limit."
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 200, height: 24))
        field.stringValue = String(settings.cap)
        alert.accessoryView = field
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn,
           let v = Int(field.stringValue.filter(\.isNumber)), v > 0 {
            settings.cap = v
            settings.autoCap = false   // a manual choice overrides auto-calibration
            onChange()
        }
    }

    @objc private func toggleLogin() {
        let svc = SMAppService.mainApp
        do {
            if svc.status == .enabled { try svc.unregister() } else { try svc.register() }
            if svc.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
        } catch {
            let a = NSAlert(error: error)
            a.informativeText = "Launch at login only works for the built app (make app), not for swift run.\n\n\(error.localizedDescription)"
            a.runModal()
        }
    }
}
