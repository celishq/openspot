import Foundation

public struct HubListItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case page(SettingsPage.Section)
        case own(HubOwnSpot)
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
        get { if case .own(let own) = kind { own } else { nil } }
        set { if let newValue { kind = .own(newValue) } }
    }

    public var store: HubStoreSpot? {
        get { if case .store(let store) = kind { store } else { nil } }
        set { if let newValue { kind = .store(newValue) } }
    }

    public var spot: Spot? {
        own?.spot ?? store?.spot
    }

    public var status: HubStatus? {
        own?.status ?? store?.status
    }

    public var place: HubPlace? {
        status?.place
    }

    public var note: String? {
        own?.status.place?.note
    }

    public var icon: HubIcon {
        switch kind {
        case .page(let section): .page(section)
        case .own(let own): .spot(own.spot)
        case .store(let store): .spot(store.spot)
        case .setting(let found): .setting(found)
        }
    }

    public var hasUpdate: Bool {
        status?.hasUpdate == true
    }

    public var needsYou: Bool {
        own?.need != nil
    }

    public var removalRight: StoreRemovals.Right? {
        own?.removalRight ?? store?.removalRight
    }

    var listing: SpotListing? {
        own?.listing ?? store?.listing
    }

    public var offer: HubOffer? {
        own?.offer ?? store?.offer
    }

    public var mark: HubMark? {
        own?.mark ?? store?.mark
    }

    mutating func take(_ proposal: Proposal?) {
        guard store != nil else { return }
        store?.proposal = proposal
        if case .judging(let verdict)? = proposal?.state { act = .judging(verdict) }
    }
}
