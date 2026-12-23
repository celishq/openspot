import Foundation

struct Gift {
    static let kind = 1059
    private static let sealKind = 13
    private static let messageKind = 14
    private static let mostShift = 172_800

    let event: NostrEvent

    init(event: NostrEvent) {
        self.event = event
    }

    init(_ content: String, tags: [[String]] = [], from sender: AccountKey, to reader: String, answering gift: String? = nil, at date: Date = Date(), expiration: Date? = nil) throws {
        let message = NostrEvent(unsignedKind: Self.messageKind, tags: [["p", reader]] + tags, content: content, publicKey: sender.publicKey, at: date)
        let seal = try NostrEvent.sign(kind: Self.sealKind, tags: [], content: sender.conversation(with: reader).lock(message.unsignedLine), by: sender, at: Self.shifted(date))
        let outside = try AccountKey.random()
        let answers = gift.map { [["e", $0]] } ?? []
        let expires = expiration.map { [["expiration", String(Int($0.timeIntervalSince1970))]] } ?? []
        event = try NostrEvent.sign(kind: Self.kind, tags: [["p", reader]] + answers + expires, content: outside.conversation(with: reader).lock(seal.line), by: outside, at: Self.shifted(date))
    }

    var expiration: Date? {
        event.value(of: "expiration").flatMap(Int.init).map { Date(timeIntervalSince1970: TimeInterval($0)) }
    }

    func opened(by key: AccountKey) throws -> GiftMessage {
        guard event.kind == Self.kind, event.value(of: "p") == key.publicKey, event.isAuthentic else { throw SpotError.fault("This is no gift for the key.") }
        let seal = try NostrEvent(line: key.conversation(with: event.publicKey).open(event.content))
        guard seal.kind == Self.sealKind, seal.isAuthentic else { throw SpotError.fault("The seal of the gift does not hold.") }
        let message = try NostrEvent(unsignedLine: key.conversation(with: seal.publicKey).open(seal.content))
        guard message.hasItsID else { throw SpotError.fault("The message of the gift does not match its id.") }
        guard message.publicKey == seal.publicKey else { throw SpotError.fault("The message names another sender than its seal.") }
        return GiftMessage(id: message.id, kind: message.kind, sender: message.publicKey, createdAt: message.createdAt, tags: message.tags, content: message.content)
    }

    private static func shifted(_ date: Date) -> Date {
        date.addingTimeInterval(-TimeInterval(Int.random(in: 0..<mostShift)))
    }
}
