import Foundation

public struct KeyMap: Equatable, Sendable {
    public let marks: [String]
    private let owners: [String: [String: [SettingRow]]]

    public init(_ rows: [SettingRow] = []) {
        var owners: [String: [String: [SettingRow]]] = [:]
        for row in rows where row.kind == .key {
            let caps = Shortcut.caps(row.value ?? "")
            guard let key = caps.last else { continue }
            owners[caps.dropLast().joined(), default: [:]][key, default: []].append(row)
        }
        self.owners = owners
        marks = owners.sorted { ($0.value.count, $1.key) > ($1.value.count, $0.key) }.map(\.key)
    }

    public func owners(of key: String, with marks: String) -> [SettingRow] {
        owners[marks]?[key] ?? []
    }
}
