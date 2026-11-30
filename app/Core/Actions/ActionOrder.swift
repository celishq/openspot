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

    static func id(of action: CommandAction?) -> String? {
        guard case .take(let spot, let name)? = action?.kind else { return nil }
        return id(of: name, in: spot)
    }

    static func ranked<Item>(_ items: [Item], by list: [String], id: (Item) -> String) -> [Item] {
        let split = list.firstIndex(of: others) ?? list.endIndex
        let before = Array(list[..<split]), after = Array(list[split...])
        let places = items.enumerated().map { offset, item -> (Int, Int, Int) in
            let key = id(item)
            if let index = before.firstIndex(of: key) { return (0, index, offset) }
            if let index = after.firstIndex(of: key) { return (2, index, offset) }
            return (1, 0, offset)
        }
        return items.indices.sorted { places[$0] < places[$1] }.map { items[$0] }
    }

    static func first(_ id: String, in list: [String]) -> [String] {
        closed([id] + list.filter { $0 != id })
    }

    static func moved(_ id: String, beside target: String, after: Bool, in ids: [String]) -> [String] {
        var rest = ids.filter { $0 != id }
        let place = rest.firstIndex(of: target).map { after ? $0 + 1 : $0 } ?? rest.count
        rest.insert(id, at: place)
        return closed(rest)
    }

    static func closed(_ list: [String]) -> [String] {
        list.contains(others) ? list : list + [others]
    }
}
