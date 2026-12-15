import Observation

@MainActor
@Observable
final class HubTileSight {
    var isInSight: Bool

    init(isInSight: Bool) {
        self.isInSight = isInSight
    }
}
