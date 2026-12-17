import CoreGraphics
import Foundation

struct SpotSystemWindow {
    let number: CGWindowID
    let pid: pid_t

    static func readAll() -> [SpotSystemWindow] {
        let rows = CGWindowListCopyWindowInfo([.optionAll, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return rows.compactMap { row in
            guard row[kCGWindowLayer as String] as? Int == 0, let number = row[kCGWindowNumber as String] as? CGWindowID, let pid = row[kCGWindowOwnerPID as String] as? pid_t else { return nil }
            return SpotSystemWindow(number: number, pid: pid)
        }
    }
}
