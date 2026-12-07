import Foundation

extension SpotsModel {
    enum PressChange {
        case cut
        case move
    }

    func asOnePress<T>(_ work: () -> T) -> T {
        pressDepth += 1
        defer {
            pressDepth -= 1
            if pressDepth == 0, hintIsStale || peekPane.isPeeking { takePeek() }
            if pressDepth == 0, hintIsStale { takeHint() }
            if pressDepth == 0 { pressChange = nil }
        }
        return work()
    }
}
