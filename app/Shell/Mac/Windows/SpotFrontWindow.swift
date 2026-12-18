import AppKit
import OpenspotCore

enum SpotFrontWindow {
    static func frame(of app: NSRunningApplication?) -> CGRect? {
        guard let app else { return nil }
        let bounds = SpotSystemWindow.readOnScreen().first { $0.pid == app.processIdentifier && $0.isNormal }?.bounds
        return bounds.map { ScreenPlace.frame(ofBounds: $0, mainHeight: NSScreen.screens.first?.frame.maxY ?? 0) }
    }
}
