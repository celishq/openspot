import Foundation

public enum LookTarget: Hashable, Sendable {
    case panel
    case everyCard
    case card(String)
    case field
    case hint

    public static let everyCardID = "every-spot"
    public static let fieldID = "search-field"
    public static let hintID = "key-hints"

    public init(_ id: String?) {
        switch id {
        case nil: self = .panel
        case Self.everyCardID?: self = .everyCard
        case Self.fieldID?: self = .field
        case Self.hintID?: self = .hint
        case let id?: self = .card(id)
        }
    }

    public var id: String? {
        switch self {
        case .panel: nil
        case .everyCard: Self.everyCardID
        case .card(let id): id
        case .field: Self.fieldID
        case .hint: Self.hintID
        }
    }

    public static let frameMark: Character = "@"

    public static func card(_ spot: String, on frame: LookFrame) -> LookTarget {
        .card("\(spot)\(frameMark)\(frame.name)")
    }

    public var spot: String? {
        guard case .card(let id) = self else { return nil }
        return id.split(separator: Self.frameMark, maxSplits: 1).first.map(String.init) ?? id
    }

    public var isCard: Bool {
        if case .card = self { true } else { false }
    }

    public static func holds(_ id: String) -> Bool {
        !id.isEmpty && !id.contains { $0 == "\"" || $0 == "\\" || $0.isNewline }
    }
}
