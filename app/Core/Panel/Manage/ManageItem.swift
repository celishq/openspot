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

    public var offer: ManageOffer? {
        switch kind {
        case .store where !isInstalled: .get
        case .spot where hasUpdate: .update
        case .page, .account, .row, .spot, .store: nil
        }
    }

    public var facts: [ManageFact] {
        var facts = [ManageFact(name: "Location", value: location.title)]
        if let size { facts.append(ManageFact(name: "Size", value: size.name.capitalized)) }
        if spot != nil { facts.append(ManageFact(name: "Signed by", value: author ?? "No one")) }
        if isYours {
            facts.append(ManageFact(name: "On the Panel", value: isOnPanel ? "Yes" : "No"))
            facts.append(ManageFact(name: "Running", value: isRunning ? "Yes" : "No"))
        }
        return facts
    }
}
