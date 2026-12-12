import Foundation

public struct RelaySignIn: Sendable {
    static let kind = 22242

    let key: AccountKey

    func event(answering challenge: String, of relay: URL, at date: Date = Date()) throws -> NostrEvent {
        try NostrEvent.sign(kind: Self.kind, tags: [["relay", relay.absoluteString], ["challenge", challenge]], content: "", by: key, at: date)
    }
}
