import Foundation

@MainActor
public protocol InputState: AnyObject {
    var isPointerOverDrop: Bool { get }
    var draggedPaths: [String] { get }
    func mediaType(of path: String) -> String
    var isMouseDown: Bool { get }
    var pastedPaths: [String] { get }
    var frontApp: MacApp? { get }
    func takesDrop(at point: CGPoint) -> Bool
}

extension InputState {
    public var frontApp: MacApp? {
        nil
    }

    public func takesDrop(at point: CGPoint) -> Bool {
        false
    }
}
