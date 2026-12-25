import Foundation

public struct HubListItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case page(SettingsPage.Section)
        case spot(HubOwnSpot)
        case store(HubStoreSpot)
        case setting(FoundSetting)
    }

    public let id: String
    public internal(set) var kind: Kind
    public let title: String
    public let line: String
    public var act: HubAct?
    public var search: SearchText?

    public var own: HubOwnSpot? {
        get { if case .spot(let own) = kind { own } else { nil } }
        set { if let newValue { kind = .spot(newValue) } }
    }

    public var offered: HubStoreSpot? {
        get { if case .store(let offered) = kind { offered } else { nil } }
        set { if let newValue { kind = .store(newValue) } }
    }

    public var spot: Spot? {
        own?.spot ?? offered?.spot
    }

    public var standing: HubStanding? {
        own?.standing ?? offered?.standing
    }

    public var place: HubPlace? {
        standing?.place
    }

    public var note: String? {
        own?.standing.place?.note
    }

    public var icon: HubIcon {
        switch kind {
        case .page(let section): .page(section)
        case .spot(let own): .spot(own.spot)
        case .store(let offered): .spot(offered.spot)
        case .setting(let found): .setting(found)
        }
    }

    public var hasUpdate: Bool {
        standing?.hasUpdate == true
    }

    public var needsYou: Bool {
        own?.need != nil
    }

    public var removalRight: StoreRemovals.Right? {
        own?.removalRight ?? offered?.removalRight
    }

    var listing: SpotListing? {
        own?.listing ?? offered?.listing
    }

    public var offer: HubOffer? {
        own?.offer ?? offered?.offer
    }

    public var mark: HubMark? {
        own?.mark ?? offered?.mark
    }

    mutating func take(_ proposal: Proposal?) {
        guard offered != nil else { return }
        offered?.proposal = proposal
        if case .judging(let verdict)? = proposal?.state { act = .judging(verdict) }
    }
}
