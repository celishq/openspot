import Foundation

public struct SpotOpenRow: Identifiable, Equatable, Sendable {
    public let place: SpotPlace?
    public let title: String
    public let key: SettingRow?
    public let toggle: SettingRow?

    public var id: String {
        place?.key ?? key?.item ?? title
    }

    public var isPanel: Bool {
        place == .panel
    }
}
