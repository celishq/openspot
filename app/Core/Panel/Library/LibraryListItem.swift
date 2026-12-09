import Foundation

public struct LibraryListItem: Identifiable, Equatable, Sendable {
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
    public var location = LibraryLocation.openspot
    public var size: SpotSize?
    public var isRunning = false
    public var needsYou = false
    public var standing = LibraryStanding()
    public var isInstalled = false
    public var isInstalling = false
    public var canRemove = false
    public var author: String?
    public var version: String?
    public var updated: String?
    public var published: Date?
    public var isEdited = false
    public var search: SearchText?

    public var spot: Spot? {
        switch kind {
        case .page, .account, .row: nil
        case .spot(let spot), .store(let spot): spot
        }
    }

    public var panel: PanelMembership {
        get { standing.panel }
        set { standing.panel = newValue }
    }

    public var hasUpdate: Bool {
        get { standing.hasUpdate }
        set { standing.hasUpdate = newValue }
    }

    public var fix: String? {
        get { standing.fix }
        set { standing.fix = newValue }
    }

    public var isYours: Bool {
        if case .spot = kind { true } else { false }
    }

    public var offer: LibraryOffer? {
        switch kind {
        case .store where !isInstalled: isInstalling ? .installing : .get
        case .spot, .store: fix.map(LibraryOffer.allow) ?? (hasUpdate ? .update : isYours ? nil : .openInLibrary)
        case .page, .account, .row: nil
        }
    }

    public var stage: LibraryStage {
        guard case .spot(let spot) = kind else { return .card }
        switch panel {
        case .on: return .onPanel
        case .off: return .card
        case .none: return .searchField(spot.uses.contains(.attachment) ? .attachment : .search)
        }
    }

    public func stage(isPaneShown: Bool) -> LibraryStage {
        stage == .onPanel && !isPaneShown ? .card : stage
    }

    public var isInSearch: Bool {
        if case .searchField = stage { true } else { false }
    }

    public var note: String? {
        isInSearch ? "Works from the search field. It has no card for the panel." : nil
    }

    public var mark: LibraryMark? {
        switch kind {
        case .store: hasUpdate ? .update : isInstalled ? .installed : .get
        case .spot: needsYou ? .needsYou : hasUpdate ? .update : isRunning ? .running : nil
        case .page, .account, .row: nil
        }
    }

    public var panelAct: LibraryPanelAct? {
        guard isYours || isInstalled else { return nil }
        switch panel {
        case .on: return .remove
        case .off: return .add
        case .none: return nil
        }
    }

    public var parts: [LibraryPart] {
        switch kind {
        case .spot: [.stage, .title, .banner, .settings, .openIt, .hidden, .permissions, .about]
        case .store: [.stage, .title, .facts, .about]
        case .page, .account, .row: []
        }
    }
}
