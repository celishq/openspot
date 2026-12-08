import Foundation

public struct ManageItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case page(SettingsPage.Section)
        case account
        case spot(Spot)
        case store(Spot)
        case row(SettingRow)
    }

    public let id: String
    public let kind: Kind
    public let title: String
    public let line: String
    public var location = ManageLocation.openspot
    public var size: SpotSize?
    public var isRunning = false
    public var needsYou = false
    public var isOffPanel = false
    public var isOnPanel = false
    public var hasUpdate = false
    public var isInstalled = false
    public var isInstalling = false
    public var canRemove = false
    public var fix: String?
    public var author: String?
    public var version: String?
    public var updated: String?
    public var published: Date?
    public var isEdited = false
    public var samples: SpotSamples?

    public var spot: Spot? {
        switch kind {
        case .page, .account, .row: nil
        case .spot(let spot), .store(let spot): spot
        }
    }

    public var isYours: Bool {
        if case .spot = kind { true } else { false }
    }

    public var hasHero: Bool {
        spot != nil
    }

    public var offer: ManageOffer? {
        switch kind {
        case .store where !isInstalled: isInstalling ? .installing : .get
        case .spot, .store: fix.map(ManageOffer.allow) ?? (hasUpdate ? .update : panelAct.map(ManageOffer.panel))
        case .page, .account, .row: nil
        }
    }

    public var stage: ManageStage {
        guard case .spot(let spot) = kind else { return .card }
        if isOnPanel { return .onPanel }
        if isOffPanel { return .card }
        return .searchField(spot.uses.contains(.attachment) ? .attachment : .search)
    }

    public var isInSearch: Bool {
        if case .searchField = stage { true } else { false }
    }

    public var note: String? {
        isInSearch ? "Works from the search field. It has no card for the panel." : nil
    }

    public func byline(from page: StorePage?) -> String {
        let page = page?.id == id ? page : nil
        return [author ?? page?.authors.first?.name, version ?? page?.version].compactMap { $0 }.joined(separator: " · ")
    }

    public var opensAbout: Bool {
        if case .store = kind { true } else { false }
    }

    public var mark: ManageMark? {
        switch kind {
        case .store: hasUpdate ? .update : isInstalled ? .installed : .get
        case .spot: needsYou ? .needsYou : hasUpdate ? .update : isRunning ? .running : nil
        case .page, .account, .row: nil
        }
    }

    public var panelAct: ManagePanelAct? {
        guard isYours || isInstalled else { return nil }
        if isOnPanel { return .remove }
        return isOffPanel ? .add : nil
    }

    public var information: SpotInformation {
        SpotInformation(author: author, version: version, updated: updated, signer: author, isEdited: isEdited)
    }

    public var facts: [ManageFact] {
        switch kind {
        case .spot, .store: information.facts + (opensAbout ? [] : [ManageFact(name: "Location", value: location.title)])
        case .page, .account, .row: [ManageFact(name: "Location", value: location.title)]
        }
    }

    public var signedLine: String {
        information.signedLine
    }
}
