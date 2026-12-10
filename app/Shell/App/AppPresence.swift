import AppKit
import OpenspotCore

@MainActor
enum AppPresence {
    private static var windows = WorkWindows()
    static weak var panel: NSWindow?

    static func open() {
        windows.open()
        NSApp.setActivationPolicy(.regular)
        NSApp.activate(ignoringOtherApps: true)
    }

    static func close() {
        windows.close()
        settle()
    }

    static func settle() {
        guard !windows.isRegular, panel?.isVisible != true else { return }
        if NSApp.activationPolicy() != .accessory { NSApp.setActivationPolicy(.accessory) }
    }
}
