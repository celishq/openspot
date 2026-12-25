import Foundation

public struct HubListItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case page(SettingsPage.Section)
        case spot(Spot)
        case store(Spot)
        case setting(FoundSetting)

        public var spot: Spot? {
            switch self {
            case .page, .setting: nil
            case .spot(let spot), .store(let spot): spot
            }
        }
    }

    public let id: String
    public let kind: Kind
    public let title: String
    public let line: String
    public var location = HubLocation.openspot
    public var size: SpotSize?
    public var isRunning = false
    public var attention: HubAttention?
    public var standing = HubStanding()
    public var isInstalled = false
    public var proposal: Proposal? {
        didSet {
            if case .judging(let verdict)? = proposal?.state { act = .judging(verdict) }
        }
    }
    public var inStore: PublishState?
    public var act: HubAct?
    public var removalRight: StoreRemovals.Right?
    public var canRemove = false
    public var author: String?
    public var version: Int?
    public var updated: String?
    public var published: Date?
    public var isEdited = false
    public var search: SearchText?
    public var picture: URL?
    public var level: SpotLevel?

    public var spot: Spot? {
        kind.spot
    }

    public var place: HubPlace? {
        standing.place
    }

    public var hasUpdate: Bool {
        standing.hasUpdate
    }

    public var fix: String? {
        standing.fix
    }

    public var isYours: Bool {
        if case .spot = kind { true } else { false }
    }

    public var offer: HubOffer? {
        switch kind {
        case .store where proposal != nil: if case .judged(let verdict)? = proposal?.state { .judged(verdict) } else { .approve }
        case .store where !isInstalled: .get
        case .spot, .store: fix.map(HubOffer.allow) ?? (hasUpdate ? .update : isYours ? publishState?.offer : .openInSpots)
        case .page, .setting: nil
        }
    }

    public var need: HubAttention? {
        guard attention != .permission, case .released(_, let status)? = publishState else { return attention }
        return switch status {
        case .rejected: .rejected
        case .removed(reason: .some): .removed
        default: attention
        }
    }

    public var needsYou: Bool {
        need != nil
    }

    public var publishState: PublishState? {
        inStore?.local(version: version, isEdited: isEdited)
    }

    private var isChanged: Bool {
        if case .changed = publishState { true } else { false }
    }

    public func stage(isPaneShown: Bool) -> HubStage? {
        picture.map(HubStage.picture) ?? place?.stage(isPaneShown: isPaneShown)
    }

    public var mark: HubMark? {
        switch kind {
        case .store: hasUpdate ? .update : isInstalled ? .installed : .get
        case .spot where place == .turnedOff: .off
        case .spot: need.map(HubMark.needsYou) ?? (hasUpdate ? .update : isChanged ? .changed : isRunning ? .running : nil)
        case .page, .setting: nil
        }
    }
}
