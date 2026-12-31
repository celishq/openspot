import Foundation
import Observation

@MainActor
@Observable
public final class FileSends {
    private var shares: [FormFile.ID: Double] = [:]
    @ObservationIgnored private var tasks: [FormFile.ID: Task<Void, Never>] = [:]
    @ObservationIgnored var holdsSave = false

    nonisolated deinit {}

    public func share(of id: FormFile.ID) -> Double {
        shares[id] ?? 0
    }

    func start(_ id: FormFile.ID, _ task: Task<Void, Never>) {
        tasks[id] = task
    }

    func hear(_ share: Double, of id: FormFile.ID) {
        let whole = (share * 100).rounded(.down) / 100
        guard tasks[id] != nil, shares[id] != whole else { return }
        shares[id] = whole
    }

    func end(_ id: FormFile.ID) {
        tasks.removeValue(forKey: id)?.cancel()
        if shares[id] != nil { shares[id] = nil }
    }

    func endAll() {
        holdsSave = false
        for id in tasks.keys { end(id) }
    }
}
