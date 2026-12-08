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
    public var canRemove = false
    public var fix: String?
    public var author: String?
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

    public var hasPreview: Bool {
        if case .store = kind { !isInstalled } else { false }
    }

    public var offer: ManageOffer? {
        switch kind {
        case .store where !isInstalled: .get
        case .spot where hasUpdate: .update
        case .spot: fix.map(ManageOffer.allow)
        case .page, .account, .row, .store: nil
        }
    }

    public var opensAbout: Bool {
        if case .store = kind { true } else { false }
    }

    public var mark: ManageMark? {
        switch kind {
        case .store: isInstalled ? nil : .get
        case .spot: needsYou ? .needsYou : hasUpdate ? .update : isRunning ? .running : nil
        case .page, .account, .row: nil
        }
    }

    public var panelAct: ManagePanelAct? {
        guard isYours else { return nil }
        if isOnPanel { return .remove }
        return isOffPanel ? .add : nil
    }

    public var facts: [ManageFact] {
        [ManageFact(name: "Location", value: location.title)]
    }
}
