public enum KeyState: Equatable, Sendable {
    case free
    case used(SettingRow)
    case clash(SettingRow)
    case closed(String)

    public var owner: SettingRow? {
        switch self {
        case .used(let row), .clash(let row): row
        case .free, .closed: nil
        }
    }
}
