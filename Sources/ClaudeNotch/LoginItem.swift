import Foundation
import ServiceManagement

/// Launch at login via SMAppService. Turned on once on first launch, so the pill is there
/// whenever the Claude app starts; the user can switch it off in the menu.
@MainActor
enum LoginItem {
    static var statusText: String {
        switch SMAppService.mainApp.status {
        case .enabled: "on"
        case .requiresApproval: "waiting for approval in System Settings → General → Login Items"
        case .notRegistered: "off"
        case .notFound: "unavailable (run the built .app, not swift run)"
        @unknown default: "unknown"
        }
    }

    static func enableOnFirstLaunch() {
        let key = "loginItemInitialized"
        guard !UserDefaults.standard.bool(forKey: key), Bundle.main.bundleURL.pathExtension == "app" else { return }
        UserDefaults.standard.set(true, forKey: key)
        try? SMAppService.mainApp.register()
    }
}
