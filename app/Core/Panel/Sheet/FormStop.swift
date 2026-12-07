public enum FormStop: Hashable, Sendable {
    case field(String)
    case save

    public var field: String? {
        if case .field(let name) = self { name } else { nil }
    }
}
