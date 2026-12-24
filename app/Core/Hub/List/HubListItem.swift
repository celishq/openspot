import Foundation

public struct HubListItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case page(SettingsPage.Section)
        case pageOf(Spot)
        case spot(Spot)
        case store(Spot)
        case row(SettingRow)

        public var spot: Spot? {
            switch self {
            case .page, .pageOf, .row: nil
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
    public var canRemove = false
    public var author: String?
    public var version: Int?
    public var updated: String?
    public var published: Date?
    public var isEdited = false
    public var isOff = false
    public var search: SearchText?
    public var picture: URL?

    public var spot: Spot? {
        kind.spot
    }

    func cardSize(with card: SampleCard?) -> SpotSize? {
        switch kind {
        case .spot(let spot): size ?? spot.size
        case .store(let spot): card?.size ?? spot.size
        case .page, .pageOf, .row: nil
        }
    }

    public var panel: PanelMembership {
        get { standing.panel }
        set { standing.panel = newValue }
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
        case .page, .pageOf, .row: nil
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

    public var cardStanding: CardStanding? {
        guard isYours else { return nil }
        if isOff { return .off }
        return switch panel {
        case .on: .onPanel
        case .off: .offPanel
        case .none: .noCard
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

    public var stage: HubStage {
        guard case .spot(let spot) = kind else { return .card }
        switch panel {
        case .on: return .onPanel
        case .off: return .card
        case .none where spot.places.isEmpty && spot.commands.isEmpty && !spot.triggers.search: return .background
        case .none: return .searchField(spot.uses.contains(.attachment) ? .attachment : .search)
        }
    }

    public func stage(isPaneShown: Bool) -> HubStage {
        picture.map(HubStage.picture) ?? (stage == .onPanel && !isPaneShown ? .card : stage)
    }

    public var isInSearch: Bool {
        if case .searchField = stage { true } else { false }
    }

    public var note: String? {
        switch stage {
        case .searchField: "Works from the search field. It has no card for the panel."
        case .background: "Works in the background. It has no card for the panel."
        case .card, .onPanel, .picture: nil
        }
    }

    public var mark: HubMark? {
        switch kind {
        case .store: hasUpdate ? .update : isInstalled ? .installed : .get
        case .spot where isOff: .off
        case .spot: need.map(HubMark.needsYou) ?? (hasUpdate ? .update : isChanged ? .changed : isRunning ? .running : nil)
        case .page, .pageOf, .row: nil
        }
    }

    public var panelAct: HubPanelAct? {
        guard isYours || isInstalled else { return nil }
        switch panel {
        case .on: return .remove
        case .off: return .add
        case .none: return nil
        }
    }

    public var parts: [HubPart] {
        switch kind {
        case .spot: [.stage, .title, .banner, .settings, .openIt, .hidden, .permissions, .about]
        case .store: [.stage, .title, .facts, .about]
        case .pageOf: [.title, .settings, .openIt]
        case .page, .row: []
        }
    }
}
