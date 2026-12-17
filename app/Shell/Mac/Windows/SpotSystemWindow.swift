import CoreGraphics
import Foundation

struct SpotSystemWindow {
    private let row: [String: Any]

    static func readAll() -> [SpotSystemWindow] {
        read([.optionAll, .excludeDesktopElements])
    }

    static func readOnScreen() -> [SpotSystemWindow] {
        read([.optionOnScreenOnly, .excludeDesktopElements])
    }

    static func readOne(_ number: CGWindowID) -> SpotSystemWindow? {
        read(.optionIncludingWindow, number).first
    }

    private static func read(_ options: CGWindowListOption, _ number: CGWindowID = kCGNullWindowID) -> [SpotSystemWindow] {
        (CGWindowListCopyWindowInfo(options, number) as? [[String: Any]] ?? []).map(SpotSystemWindow.init)
    }

    var number: CGWindowID { row[kCGWindowNumber as String] as? CGWindowID ?? kCGNullWindowID }
    var pid: pid_t { row[kCGWindowOwnerPID as String] as? pid_t ?? 0 }
    var owner: String { row[kCGWindowOwnerName as String] as? String ?? "" }
    var title: String? { row[kCGWindowName as String] as? String }
    var isNormal: Bool { row[kCGWindowLayer as String] as? Int == 0 }
    var isVisible: Bool { row[kCGWindowAlpha as String] as? Double ?? 1 > 0 }
    var bounds: CGRect? { (row[kCGWindowBounds as String] as? NSDictionary).flatMap { CGRect(dictionaryRepresentation: $0) } }
}
