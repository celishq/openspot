import Foundation

extension SpotsModel {
    enum PressChange {
        case cut
        case move
    }

    @discardableResult
    func asOnePress<T>(_ work: () throws -> T) rethrows -> T {
        pressDepth += 1
        defer {
            if pressDepth == 1, frontAtEnd == .panel { bringFront() }
            if pressDepth == 1 { takePick() }
            if pressDepth == 1, hintIsStale || peekPane.isPeeking { takePeek() }
            if pressDepth == 1, hintIsStale { takeHint() }
            if pressDepth == 1, frontAtEnd == .hub { bringFront() }
            pressDepth -= 1
            if pressDepth == 0 { pressChange = nil }
        }
        return try work()
    }

    private func bringFront() {
        guard let front = frontAtEnd else { return }
        frontAtEnd = nil
        guard isHubOpen == (front == .hub) else { return }
        host.bringFront(front)
    }
}
