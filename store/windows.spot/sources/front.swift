import AppKit

/// The front app, its front window and the usable area of each display, from the top left of the main display.
struct Front {
    let app: NSRunningApplication?
    let window: Held?
    let areas: [CGRect]

    /// Reads the window list, which needs no permission, so the board shows before any call to Openspot.
    static func read() -> Front {
        let app = NSWorkspace.shared.frontmostApplication
        let top = NSScreen.screens.first?.frame.maxY ?? 0
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var held: Held?
        if let pid = app?.processIdentifier,
           let row = list.first(where: { ($0[kCGWindowOwnerPID as String] as? pid_t) == pid && ($0[kCGWindowLayer as String] as? Int) == 0 }),
           let number = row[kCGWindowNumber as String] as? Int,
           let bounds = row[kCGWindowBounds as String] as! CFDictionary?,
           let frame = CGRect(dictionaryRepresentation: bounds) {
            held = Held(id: "\(pid)-\(number)", frame: frame)
        }
        let areas = NSScreen.screens.map { screen in
            let area = screen.visibleFrame
            return CGRect(x: area.minX, y: top - area.maxY, width: area.width, height: area.height)
        }
        return Front(app: app, window: held, areas: areas)
    }
}
