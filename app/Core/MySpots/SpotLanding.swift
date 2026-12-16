import Foundation

enum SpotLanding: Equatable, Sendable {
    case add(String?)
    case replace(String)
    case update(String, of: String, command: String)
    case revert(String, of: String, command: String)

    var folder: String? {
        switch self {
        case .add(let folder): folder
        case .replace(let folder), .update(let folder, _, _), .revert(let folder, _, _): folder
        }
    }

    var cleared: [String] {
        switch self {
        case .add, .update: []
        case .replace(let folder), .revert(let folder, _, _): [folder]
        }
    }

    var predecessor: String? {
        switch self {
        case .add, .replace: nil
        case .update(_, let source, _), .revert(_, let source, _): source
        }
    }

    var command: String? {
        switch self {
        case .add, .replace: nil
        case .update(_, _, let command), .revert(_, _, let command): command
        }
    }
}
