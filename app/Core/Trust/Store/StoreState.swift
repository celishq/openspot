public enum StoreState: Equatable, Sendable {
    case ready
    case loading
    case empty
    case failed(StoreFault)

    public var line: String? {
        switch self {
        case .ready, .loading: nil
        case .empty: "No spots yet"
        case .failed(.unreachable): "Can't reach this store right now"
        case .failed(.refused): "The store's relay refused to list its spots"
        case .failed(let fault): fault.errorDescription.map { $0.hasSuffix(".") ? String($0.dropLast()) : $0 }
        }
    }
}
