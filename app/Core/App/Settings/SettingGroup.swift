import Foundation

public struct SettingGroup: Identifiable, Equatable, Sendable {
    public let title: String?
    public let rows: [SettingRow]

    public var id: String {
        rows.first?.item ?? title ?? ""
    }
}
