import Foundation

@MainActor
public protocol InputState: AnyObject {
    var isPointerOverDrop: Bool { get }
    var draggedPaths: [String] { get }
    var isMouseDown: Bool { get }
    var pastedPaths: [String] { get }
    var frontApp: FrontApp? { get }
    func takesDrop(at point: CGPoint) -> Bool
}

extension InputState {
    public var frontApp: FrontApp? {
        nil
    }

    public func takesDrop(at point: CGPoint) -> Bool {
        false
    }
}
