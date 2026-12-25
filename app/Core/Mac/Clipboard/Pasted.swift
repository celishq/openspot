import Foundation

public enum Pasted: Sendable, Equatable {
    case text(String)
    case files([URL])

    public var text: String {
        switch self {
        case .text(let text): text
        case .files(let files): files.map(\.path).joined(separator: "\n")
        }
    }

    init?(joining values: [Pasted]) {
        guard !values.isEmpty else { return nil }
        let files = values.compactMap { value in if case .files(let files) = value { files } else { nil } }
        self = files.count == values.count ? .files(files.flatMap { $0 }) : .text(values.map(\.text).joined(separator: "\n"))
    }
}
