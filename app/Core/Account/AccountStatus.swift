import Foundation

public struct AccountStatus: PrintedRecord, Equatable, Sendable {
    public static let about = [
        SettingsFact("Shows an update is yours", "checkmark.seal"),
        SettingsFact("Kept in iCloud Keychain", "icloud"),
        SettingsFact("12 words bring it back", "list.number"),
        SettingsFact("Anyone with the words is you", "eye.slash"),
        SettingsFact("Nobody can reset them", "exclamationmark.triangle", isWarning: true)
    ]

    public let signedIn: Bool
    public let id: String?
    public let npub: String?
    public let handle: String?
    public let since: String?
    public let claimed: Bool?
    public let backedUp: Bool?
    public let sync: Bool?

    public var sinceLine: String? {
        since.flatMap(Self.sinceLine)
    }

    static func sinceLine(of day: String) -> String? {
        let parts = day.split(separator: "-")
        guard parts.count == 3, let month = Int(parts[1]), (1...12).contains(month) else { return nil }
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "en")
        return "Since \(calendar.standaloneMonthSymbols[month - 1]) \(parts[0])"
    }

    public var shortNpub: String? {
        npub.map(AccountKey.short)
    }

    var blocks: [[(String, String?)]] {
        [[("item", "account"), ("signedIn", String(signedIn)), ("id", id), ("npub", npub), ("handle", handle), ("since", since), ("claimed", claimed.map(String.init)), ("backedUp", backedUp.map(String.init)), ("sync", sync.map(String.init))]]
    }
}

extension AccountStatus {
    public init(id: String?, npub: String, handle: String?, since: String?) {
        self.init(signedIn: true, id: id, npub: npub, handle: handle, since: since, claimed: nil, backedUp: nil, sync: nil)
    }

    init(_ record: AccountRecord) {
        self.init(id: record.account, npub: record.key.npub, handle: record.handle, since: record.since)
    }
}
