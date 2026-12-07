public enum StoreState: Sendable {
    case ready
    case gone
    case unfetched

    public var mark: String? {
        switch self {
        case .ready: nil
        case .gone: "Not Found"
        case .unfetched: "Not Fetched"
        }
    }
}
