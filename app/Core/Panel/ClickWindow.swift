import Foundation

@MainActor
public protocol ClickWindow: AnyObject {
    var ignoresMouseEvents: Bool { get set }
}

extension ClickWindow {
    @discardableResult
    public func takeClicks(_ takes: Bool) -> Bool {
        guard ignoresMouseEvents == takes else { return false }
        ignoresMouseEvents = !takes
        return true
    }
}
