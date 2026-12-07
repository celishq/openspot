import Foundation

struct SettingsBasis: Sendable {
    let scan: ScanResult
    let config: Config
    let lastUses: [String: [String: Date]]
}
