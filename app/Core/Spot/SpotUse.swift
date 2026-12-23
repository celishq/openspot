import Foundation

public enum SpotUse: String, CaseIterable, Codable, Sendable {
    case app, spots, screen, record, windows, color, clipboard, paste, calendar, reminders, power, network, timer, attachment, context, browser, timeline, bluetooth, display, apps, overlay
    case fullAccess = "full-access"
    case clipboardRead = "clipboard-read"
    case account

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
            guard let use = SpotUse(rawValue: word) else {
                let known = allCases.filter { !appOnly.contains($0) }.map(\.rawValue)
                throw SpotError.fault("\(name) has an unknown use in its uses: \(word). Use \(known.dropLast().joined(separator: ", ")) or \(known.last ?? "")")
            }
            uses.insert(use)
        }
        return uses
    }
}
