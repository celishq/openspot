import Foundation

struct OwnRelease: PrintedRecord, Equatable, Sendable {
    let spot, title, event: String
    let state: PublishState

    var version: Int {
        switch state {
        case .waiting(let version), .approved(let version), .rejected(let version, _): version
        case .notPublished, .changed: 0
        }
    }

    var word: String {
        switch state {
        case .approved: "approved"
        case .rejected: "rejected"
        case .waiting, .notPublished, .changed: "waiting"
        }
    }

    var blocks: [[(String, String?)]] {
        [[("spot", spot), ("title", title), ("version", String(version)), ("state", word), ("event", event), ("reason", state.reason)]]
    }

    private enum Key: String, CodingKey {
        case spot, title, version, state, event, reason
    }

    func encode(to encoder: any Encoder) throws {
        var box = encoder.container(keyedBy: Key.self)
        try box.encode(spot, forKey: .spot)
        try box.encode(title, forKey: .title)
        try box.encode(version, forKey: .version)
        try box.encode(word, forKey: .state)
        try box.encode(event, forKey: .event)
        try box.encodeIfPresent(state.reason, forKey: .reason)
    }
}
