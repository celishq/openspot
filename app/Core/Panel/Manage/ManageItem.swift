import Foundation

public struct ManageItem: Identifiable, Equatable, Sendable {
    public enum Kind: Equatable, Sendable {
        case page(SettingsPage.Section)
        case spot(Spot)
        case store(Spot)
    }

    public let id: String
    public let kind: Kind
    public let title: String
    public let line: String
    public var isRunning = false
    public var needsYou = false
    public var isOffPanel = false
    public var isOnPanel = false
    public var hasUpdate = false
    public var isInstalled = false
    public var canRemove = false
    public var fix: String?
    public var author: String?

    public var spot: Spot? {
        switch kind {
        case .page: nil
        case .spot(let spot), .store(let spot): spot
        }
    }

    public var isYours: Bool {
        if case .spot = kind { true } else { false }
    }
}
