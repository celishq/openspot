import Foundation

public enum WindowKind: Equatable, Sendable {
    case window
    case unclear
    case other

    public init(role: String?, subrole: String?) {
        self = switch (role, subrole) {
        case ("AXWindow", "AXStandardWindow"), ("AXWindow", "AXDialog"): .window
        case ("AXWindow", nil), ("AXWindow", "AXUnknown"), (nil, _), ("AXApplication", _): .unclear
        default: .other
        }
    }
}
