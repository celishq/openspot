import Foundation

public enum SpotUse: String, CaseIterable, Codable, Sendable {
    case app, spots, screen, record, windows, color, clipboard, paste, calendar, reminders, power, network, timer, attachment, context, open, timeline, bluetooth, display, apps, overlay
    case fullAccess = "full-access"
    case clipboardRead = "clipboard-read"
    case account

    static let deprecatedWords: [String: SpotUse] = ["browser": .open]

    init?(word: String) {
        guard let use = Self.deprecatedWords[word] ?? SpotUse(rawValue: word) else { return nil }
        self = use
    }

    public init(from decoder: any Decoder) throws {
        let word = try decoder.singleValueContainer().decode(String.self)
        guard let use = SpotUse(word: word) else { throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "\(word) is no use")) }
        self = use
    }

    static let free: Set<SpotUse> = [.color, .clipboard, .timer, .timeline, .attachment]

    static let named = allCases.filter { !free.contains($0) && !appOnly.contains($0) }

    static func grants(_ use: SpotUse, to uses: Set<SpotUse>, in call: String) -> Bool {
        if free.contains(use) || uses.contains(use) { return true }
        return switch use {
        case .screen: uses.contains(.record)
        case .apps: call == "browser.close" && uses.contains(.open)
        default: false
        }
    }

    static let appOnly: Set<SpotUse> = [.account]

    static func reachesAccountKey(_ uses: Set<SpotUse>, isBuiltIn: Bool) -> Bool {
        isBuiltIn && uses.contains(.account)
    }

    static func runsOutsideTheSandbox(_ uses: Set<SpotUse>) -> Bool {
        uses.contains(.fullAccess)
    }

    static func set(_ words: [String], of name: String) throws -> Set<SpotUse> {
        var uses: Set<SpotUse> = []
        for word in words {
            guard let use = SpotUse(word: word) else {
                let known = named.map(\.rawValue)
                throw SpotError.fault("\(name) has an unknown use in its uses: \(word). Use \(known.dropLast().joined(separator: ", ")) or \(known.last ?? "")")
            }
            uses.insert(use)
        }
        return uses
    }
}
