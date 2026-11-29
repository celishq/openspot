import Foundation

public struct Failure: Equatable, Sendable {
    public let line: String
    public let fix: Fix?

    public init(_ line: String, fix: Fix? = nil) {
        self.line = line
        self.fix = fix
    }

    init(_ line: String, error: Error) {
        let fix: Fix? = if case .failedWithFix(_, _, let link) = error as? SpotError { .url(link) } else { nil }
        self.init(line, fix: fix)
    }
}
