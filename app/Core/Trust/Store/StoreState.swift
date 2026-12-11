public enum StoreState: Equatable, Sendable {
    case ready
    case gone
    case unfetched
    case loading
    case empty
    case failed(RelayFault)

    public var mark: String? {
        switch self {
        case .ready, .loading, .empty, .failed: nil
        case .gone: "Not Found"
        case .unfetched: "Not Fetched"
        }
    }

    public var line: String? {
        switch self {
        case .ready, .gone, .unfetched, .loading: nil
        case .empty: "No spots yet"
        case .failed(.unreachable): "Can't reach this store right now"
        case .failed(.refused): "The store's relay refused to list its spots"
        case .failed(let fault): fault.errorDescription.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }
        }
    }
}
