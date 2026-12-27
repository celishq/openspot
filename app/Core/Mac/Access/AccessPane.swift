import Foundation
import Observation

@MainActor
@Observable
public final class AccessPane {
    public internal(set) var locks: [String: AccessLock] = [:]
    @ObservationIgnored var walk = AccessWalk()
    @ObservationIgnored var watch: Task<Void, Never>?
    @ObservationIgnored var lockRead: Task<Void, Never>?
    @ObservationIgnored var frontApp: String?

    nonisolated deinit {}

    var isInSettings: Bool {
        frontApp == SpotsModel.settingsApp
    }

    func stopWatch() {
        watch?.cancel()
        watch = nil
    }
}
