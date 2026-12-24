import AppKit
import OpenspotCore

extension NSScreen {
    var desktop: DesktopScreen? {
        guard let number = deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let id = CGDisplayCreateUUIDFromDisplayID(number)?.takeRetainedValue() else { return nil }
        return DesktopScreen(id: CFUUIDCreateString(nil, id) as String, area: visibleFrame)
    }
}
