import Foundation

public struct SettingsListEntry: Identifiable, Equatable, Sendable {
    public let text: String
    public let title: String
    public let line: String?
    public let isDefault: Bool
    public let setBy: String?

    init(text: String, isDefault: Bool, setBy: String? = nil) {
        let store = StoreAddress(text: text)
        self.text = text
        title = store?.relay ?? text
        line = store?.blossom
        self.isDefault = isDefault
        self.setBy = setBy
    }

    public var id: String {
        text
    }
}
