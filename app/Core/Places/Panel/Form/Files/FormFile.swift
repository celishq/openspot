import Foundation

public struct FormFile: Equatable, Identifiable, Sendable {
    public enum State: Equatable, Sendable {
        case coming
        case sent(String)
        case failed(String)
    }

    public let id = UUID()
    public let path: String
    public let size: Int
    public internal(set) var state: State

    public var name: String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    public var failure: String? {
        if case .failed(let why) = state { why } else { nil }
    }

    var text: String? {
        if case .sent(let text) = state { text } else { nil }
    }

    @concurrent
    static func read(_ paths: [String], sends: Bool) async -> [FormFile] {
        paths.map { path in
            let facts = try? FileManager.default.attributesOfItem(atPath: URL(fileURLWithPath: path).resolvingSymlinksInPath().path)
            let isFolder = facts?[.type] as? FileAttributeType == .typeDirectory
            let state: State = if facts == nil {
                .failed("Openspot can't read this file.")
            } else if !sends {
                .sent(path)
            } else {
                isFolder ? .failed("A folder can't be sent. Compress it first.") : .coming
            }
            return FormFile(path: path, size: isFolder ? 0 : (facts?[.size] as? Int ?? 0), state: state)
        }
    }
}
