public struct SignedHistory: Equatable, Sendable {
    public let authors: [Author]
    public let runs: [SignedRun]
    public let releases: [SignedRelease]

    public static let unsigned = SignedHistory(authors: [], runs: [], releases: [])

    public var isSigned: Bool {
        !authors.isEmpty
    }

    public var author: String {
        authors.first?.name ?? "Unsigned"
    }

    public var version: Int? {
        releases.map(\.version).max()
    }
}
