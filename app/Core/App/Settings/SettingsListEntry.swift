import Foundation

public struct SettingsListEntry: Identifiable, Equatable, Sendable {
    public let text: String
    public let title: String
    public let line: String?
    public let isDefault: Bool

    init(text: String, isDefault: Bool) {
        let store = StoreAddress(text: text)
        self.text = text
        title = store?.relay ?? text
        line = store?.blossom
        self.isDefault = isDefault
    }

    public var id: String {
        text
    }
}
