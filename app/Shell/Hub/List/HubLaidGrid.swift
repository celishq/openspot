import OpenspotCore
import Synchronization

final class HubLaidGrid: Sendable {
    private let kept: Mutex<HubGridLayout>

    init(_ grid: HubGridLayout) {
        kept = Mutex(grid)
    }

    var grid: HubGridLayout {
        kept.withLock { $0 }
    }

    func keep(_ next: HubGridLayout) {
        kept.withLock { $0 = next }
    }
}
