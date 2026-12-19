import Foundation

@MainActor
public protocol AppLife: AnyObject {
    func quit()
    func restart() -> Bool
    func showPlayground(at place: PlaygroundPlace?) async -> Bool
}

extension AppLife {
    public func quit() {}

    public func restart() -> Bool {
        false
    }

    public func showPlayground(at place: PlaygroundPlace?) async -> Bool {
        false
    }
}
