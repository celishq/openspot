import Foundation

struct OwnRelease: PrintedRecord, Codable, Hashable, Sendable {
    let spot, account, title, event: String
    let version: Int
    let status: ReleaseStatus

    var listing: SpotListing {
        SpotListing(spot: spot, account: account)
    }

    var blocks: [[(String, String?)]] {
        [[("spot", spot), ("title", title), ("version", String(version)), ("state", status.word), ("event", event), ("reason", status.reason)]]
    }

    private enum Key: String, CodingKey {
        case spot, account, title, version, state, event, reason
    }

    func encode(to encoder: any Encoder) throws {
        var box = encoder.container(keyedBy: Key.self)
        try box.encode(spot, forKey: .spot)
        try box.encode(account, forKey: .account)
        try box.encode(title, forKey: .title)
        try box.encode(version, forKey: .version)
        try box.encode(status.word, forKey: .state)
        try box.encode(event, forKey: .event)
        try box.encodeIfPresent(status.reason, forKey: .reason)
    }

    init(spot: String, account: String, title: String, event: String, version: Int, status: ReleaseStatus) {
        self.spot = spot
        self.account = account
        self.title = title
        self.event = event
        self.version = version
        self.status = status
    }

    init(from decoder: any Decoder) throws {
        let box = try decoder.container(keyedBy: Key.self)
        spot = try box.decode(String.self, forKey: .spot)
        account = try box.decode(String.self, forKey: .account)
        title = try box.decode(String.self, forKey: .title)
        event = try box.decode(String.self, forKey: .event)
        version = try box.decode(Int.self, forKey: .version)
        let reason = try box.decodeIfPresent(String.self, forKey: .reason)
        status = switch try box.decode(String.self, forKey: .state) {
        case "approved": .approved
        case "rejected": .rejected(reason: reason ?? "")
        case "removed": .removed(reason: reason)
        default: .waiting
        }
    }
}
