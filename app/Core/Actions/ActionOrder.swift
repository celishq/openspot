import Foundation

public struct ActionOrder: Equatable, Sendable {
    static let section = "action-order"
    static let others = "*"

    public private(set) var lists: [Subject.ContentType: [String]] = [:]

    init() {}

    init(document: ConfigDocument, faults: inout [String]) {
        for table in document.sections where table.name == Self.section {
            for key in table.keys {
                guard let type = Subject.ContentType(rawValue: key) else {
                    faults.append("config.toml: \(Self.section) has \(key), which is not a type. Use \(Subject.ContentType.allCases.map(\.rawValue).joined(separator: ", ")).")
                    continue
                }
                guard case .strings(let ids)? = table[key] else {
                    faults.append("config.toml: \(Self.section).\(key) is a list of actions, such as [\"openspot/things.reveal\", \"*\"].")
                    continue
                }
                lists[type] = ids
            }
        }
    }

    mutating func set(_ ids: [String]?, for type: Subject.ContentType) {
        lists[type] = ids
    }

    func list(for type: Subject.ContentType) -> [String]? {
        lists[type] ?? (type != .file && type.counts(as: .file) ? lists[.file] : nil)
    }

    static func id(of action: String, in spot: String) -> String {
        "\(spot).\(action)"
    }
}
