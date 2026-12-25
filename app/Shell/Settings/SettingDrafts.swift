import Observation

@MainActor
@Observable
final class SettingDrafts {
    var texts: [String: String] = [:]
}
