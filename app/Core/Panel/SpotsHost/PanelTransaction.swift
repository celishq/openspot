import Foundation

@MainActor
public protocol PanelTransaction: AnyObject {
    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void)
    func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void, removal: @escaping @MainActor () -> Void)
    func snap(_ body: () -> Void)
    func join(_ body: () -> Void)
    func nextFrame(_ body: @escaping @MainActor () -> Void)
    func length(of motion: PanelMotion) -> TimeInterval
}

extension PanelTransaction {
    public func change(_ motion: PanelMotion?, _ body: () -> Void, completion: @escaping @MainActor () -> Void, removal: @escaping @MainActor () -> Void) {
        change(motion, body) {
            completion()
            removal()
        }
    }

    public func snap(_ body: () -> Void) {
        change(nil, body, completion: {})
    }

    public func join(_ body: () -> Void) {
        snap(body)
    }

    public func nextFrame(_ body: @escaping @MainActor () -> Void) {
        DispatchQueue.main.async(execute: body)
    }

    public func length(of motion: PanelMotion) -> TimeInterval {
        motion.length
    }
}
