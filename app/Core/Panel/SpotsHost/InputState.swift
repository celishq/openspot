import Foundation

@MainActor
public protocol InputState: AnyObject {
    var isPointerOverDrop: Bool { get }
    var isPointerOverWindow: Bool { get }
    var draggedPaths: [String] { get }
    var isMouseDown: Bool { get }
    var pastedPaths: [String] { get }
    var frontApp: FrontApp? { get }
}

extension InputState {
    public var frontApp: FrontApp? {
        nil
    }
}
