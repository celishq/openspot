import Foundation

public enum HeadingWidth {
    nonisolated(unsafe) public private(set) static var measure: (@Sendable (String) -> CGFloat)?

    public static func take(_ next: (@Sendable (String) -> CGFloat)?) {
        measure = next
    }
}
