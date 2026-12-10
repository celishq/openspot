import AppKit
import OpenspotCore

@MainActor
enum AppPresence {
    private static var windows = WorkWindows()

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
        guard !windows.isRegular, !NSApp.windows.contains(where: { $0 is SpotsPanel && $0.isVisible }) else { return }
        if NSApp.activationPolicy() != .accessory { NSApp.setActivationPolicy(.accessory) }
    }
}
