import AppKit
import Observation
import SwiftUI

/// UI state shared between the panel controller and the SwiftUI pill.
@MainActor @Observable
final class PillState {
    var hovering = false
    var pinned = false                 // toggled by click: stays open without hover
    var contentSize = CGSize(width: 220, height: 34)
    /// Size of the camera housing on notched MacBooks (zero elsewhere); the pill flanks it.
    var notch: CGSize = .zero
    var expanded: Bool { hovering || pinned }
}

/// Borderless, non-activating panel pinned to the top-center of the primary screen, on all Spaces.
final class NotchPanel: NSPanel {
    init(size: CGSize) {
        super.init(contentRect: NSRect(origin: .zero, size: size),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        level = .statusBar                         // above normal windows and the menu bar
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isMovable = false
        hidesOnDeactivate = false
        acceptsMouseMovedEvents = true
        ignoresMouseEvents = true                  // click-through until the mouse is over the pill
    }
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

/// Owns the panel: positions it, shows it only while Claude.app runs, and handles hover.
@MainActor
final class NotchPanelController {
    static let claudeBundleID = "com.anthropic.claudefordesktop"
    /// The panel is as big as the expanded pill can get; only the pill area takes mouse events.
    private let panelSize = CGSize(width: 420, height: 360)

    let state = PillState()
    private let panel: NotchPanel
    private var monitors: [Any] = []
    private var observers: [NSObjectProtocol] = []
    var userWantsVisible = true { didSet { updateVisibility() } }

    init(rootView: some View) {
        panel = NotchPanel(size: panelSize)
        let host = FirstClickHostingView(rootView: AnyView(rootView.environment(state)))
        host.frame = NSRect(origin: .zero, size: panelSize)
        panel.contentView = host
        position()

        let ws = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didLaunchApplicationNotification, NSWorkspace.didTerminateApplicationNotification] {
            observers.append(ws.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateVisibility() }
            })
        }
        observers.append(NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.position() }
            })

        // Global monitor sees moves over other apps; local one sees moves over our panel.
        // Neither needs Accessibility permission (only key events would).
        monitors.append(NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            MainActor.assumeIsolated { self?.trackMouse() }
        } as Any)
        monitors.append(NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] e in
            MainActor.assumeIsolated { self?.trackMouse() }
            return e
        } as Any)
        updateVisibility()
    }

    var claudeIsRunning: Bool {
        NSWorkspace.shared.runningApplications.contains { $0.bundleIdentifier == Self.claudeBundleID }
    }

    func updateVisibility() {
        if userWantsVisible && claudeIsRunning {
            position()
            panel.orderFrontRegardless()
        } else {
            panel.orderOut(nil)
        }
    }

    private func position() {
        guard let screen = NSScreen.screens.first else { return }   // primary screen (has the menu bar)
        let f = screen.frame
        if let left = screen.auxiliaryTopLeftArea, let right = screen.auxiliaryTopRightArea {
            state.notch = CGSize(width: f.width - left.width - right.width, height: screen.safeAreaInsets.top)
        } else {
            state.notch = .zero
        }
        panel.setFrameOrigin(NSPoint(x: f.midX - panelSize.width / 2, y: f.maxY - panelSize.height))
    }

    /// Pill rect in screen coordinates: top-center of the panel, current content size.
    private var pillRect: NSRect {
        let s = state.contentSize
        let p = panel.frame
        return NSRect(x: p.midX - s.width / 2, y: p.maxY - s.height, width: s.width, height: s.height)
    }

    private func trackMouse() {
        guard panel.isVisible else { return }
        let inside = pillRect.insetBy(dx: -4, dy: -4).contains(NSEvent.mouseLocation)
        if inside != state.hovering {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.8)) { state.hovering = inside }
        }
        // Only the pill itself is clickable; the transparent rest of the panel stays click-through.
        panel.ignoresMouseEvents = !inside
    }
}

/// Lets the first click on the (never-key) panel reach SwiftUI instead of just focusing the window.
private final class FirstClickHostingView: NSHostingView<AnyView> {
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
}
