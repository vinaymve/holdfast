// Holdfast. Copyright (C) 2026 Holdfast contributors. GPL-3.0-or-later (see LICENSE).
// Derived from SelfControl by Charlie Stigler et al. (https://github.com/SelfControlApp/selfcontrol); rewritten in Swift with changes.
import AppKit

/// Keeps the app in the Dock normally, but once a block is running and its window is closed, drops it out of the Dock
/// so only the menu bar item remains. Opening the window again (from the menu bar, Spotlight or Finder) brings the
/// Dock icon back. The block itself is unaffected: the helper enforces it whether or not this app is running.
@MainActor
final class DockPresence {
    static let shared = DockPresence()

    /// Set by the app once its model exists.
    var blockIsActive: () -> Bool = { false }
    private var observer: NSObjectProtocol?

    func start() {
        guard observer == nil else { return }
        observer = NotificationCenter.default.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: .main) { [weak self] _ in
            // Let the window finish closing before looking at what is left on screen.
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.hideFromDockIfNeeded() } }
        }
    }

    /// A real window the user can see: not the menu bar popover (a panel) and not a hidden or closed one.
    private var hasVisibleWindow: Bool {
        NSApp.windows.contains { $0.isVisible && !($0 is NSPanel) && $0.styleMask.contains(.titled) }
    }

    private func hideFromDockIfNeeded() {
        guard blockIsActive(), !hasVisibleWindow, NSApp.activationPolicy() == .regular else { return }
        NSApp.setActivationPolicy(.accessory)
    }

    /// Puts the Dock icon back and brings the app forward. Call before showing the window.
    func showApp() {
        if NSApp.activationPolicy() != .regular { NSApp.setActivationPolicy(.regular) }
        NSApp.activate(ignoringOtherApps: true)
    }

    /// Dock icon clicked, or the app opened again while it was already running. Returns true if SwiftUI should
    /// create the window itself.
    func reopen() -> Bool {
        showApp()
        let candidates = NSApp.windows.filter { !($0 is NSPanel) && $0.styleMask.contains(.titled) }
        guard let window = candidates.first(where: { $0.identifier?.rawValue.hasPrefix("main") == true }) ?? candidates.first else { return true }
        window.makeKeyAndOrderFront(nil)
        return false
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        guard !flag || NSApp.activationPolicy() != .regular else { return true }
        return MainActor.assumeIsolated { DockPresence.shared.reopen() }
    }
}
