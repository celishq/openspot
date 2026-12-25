import Foundation

public struct HubOwnSpot: Equatable, Sendable {
    public let spot: Spot
    public var standing = HubStanding()
    public var location = HubLocation.openspot
    public var size: SpotSize?
    public var isRunning = false
    public var isEdited = false
    public var canRemove = false
    public var needsPermission = false
    public var version: Int?
    public var inStore: PublishState?
    var listing: SpotListing?
    public var removalRight: StoreRemovals.Right?
    public var picture: URL?

    init(_ spot: Spot) {
        self.spot = spot
    }

    public var publishState: PublishState? {
        inStore?.local(version: version, isEdited: isEdited)
    }

    public var need: HubAttention? {
        if needsPermission { return .permission }
        guard case .released(_, let status)? = publishState else { return nil }
        return switch status {
        case .rejected: .rejected
        case .removed(reason: .some): .removed
        default: nil
        }
    }

    var offer: HubOffer? {
        standing.offer ?? publishState?.offer
    }

    var mark: HubMark? {
        if standing.place == .turnedOff { return .off }
        if let need { return .needsYou(need) }
        if standing.hasUpdate { return .update }
        if case .changed = publishState { return .changed }
        return isRunning ? .running : nil
    }

    public func stage(isPaneShown: Bool) -> HubStage? {
        picture.map(HubStage.picture) ?? standing.place?.stage(isPaneShown: isPaneShown)
    }
}
