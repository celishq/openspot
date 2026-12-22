import Foundation

public enum TextWidth {
    nonisolated(unsafe) public private(set) static var measure: (@Sendable (String, Style.Font?) -> CGFloat)?

    public static func take(_ next: (@Sendable (String, Style.Font?) -> CGFloat)?) {
        measure = next
    }
}
