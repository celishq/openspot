import Foundation

extension SpotsModel {
    enum PressChange {
        case cut
        case move
    }

    @discardableResult
    func asOnePress<T>(_ work: () -> T) -> T {
        pressDepth += 1
        defer {
            if pressDepth == 1, isRaising {
                isRaising = false
                host.standAside(false)
            }
            if pressDepth == 1 { takePick() }
            if pressDepth == 1, hintIsStale || peekPane.isPeeking { takePeek() }
            if pressDepth == 1, hintIsStale { takeHint() }
            if pressDepth == 1, isShowingHub {
                isShowingHub = false
                if isHubOpen {
                    host.showHub(true)
                    host.standAside(true)
                }
            }
            if pressDepth == 1, isHubOpen { host.drawPaneStill() }
            pressDepth -= 1
            if pressDepth == 0 { pressChange = nil }
        }
        return work()
    }
}
