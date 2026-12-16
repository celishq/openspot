public struct KeyUse: Equatable, Sendable {
    public enum Look: Equatable, Sendable {
        case free
        case used
        case clash
        case closed
    }

    public let look: Look
    public let label: String
    public let words: String
    public var owner: SettingRow?
}
