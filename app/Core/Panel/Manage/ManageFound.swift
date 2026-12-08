import Foundation

public struct ManageFound: Equatable, Sendable {
    public let yours: [ManageItem]
    public let store: [ManageItem]
    public let settings: [ManageItem]
    public let all: [ManageItem]

    static let none = ManageFound(yours: [], store: [], settings: [])

    init(yours: [ManageItem], store: [ManageItem], settings: [ManageItem]) {
        self.yours = yours
        self.store = store
        self.settings = settings
        all = yours + store + settings
    }
}
