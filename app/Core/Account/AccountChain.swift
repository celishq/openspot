import Foundation

public struct AccountChain: Equatable, Sendable {
    public static let kind = 3060
    static let nextTag = "next"
    static let accountTag = "o"
    static let previousMarker = "prev"
    static let vouchTag = "vouch"
    static let suffixLength = 6
    static let start = Date(timeIntervalSince1970: 0)

    public let events: [NostrEvent]
    public let id: String
    public let keys: [String]
    let next: String

    public static func begin(with key: AccountKey) throws -> AccountChain {
        let event = try NostrEvent.sign(kind: kind, tags: [[nextTag, try key.next().publicKeyHash]], content: "", by: key, at: start, isRepeatable: true)
        return try AccountChain(events: [event])
    }

    public static func derive(from words: [String], through index: Int) throws -> AccountChain {
        var chain = try begin(with: AccountKey(words: words))
        for place in stride(from: 1, through: index, by: 1) { chain = try chain.rotated(to: AccountKey(words: words, index: place)) }
        return chain
    }

    public init(events: [NostrEvent]) throws {
        guard let first = events.first else { throw SpotError.fault("The proof holds an account with no events.") }
        guard first.value(of: Self.accountTag) == nil, first.event(marked: Self.previousMarker) == nil else {
            throw SpotError.fault("The first event of an account names another event, so it does not start the account.")
        }
        var keys: [String] = []
        var next: String?
        var previous: String?
        for event in events {
            guard event.kind == Self.kind, event.isAuthentic else { throw SpotError.fault("An account event does not match its signature.") }
            if let previous {
                guard event.value(of: Self.accountTag) == first.id, event.event(marked: Self.previousMarker) == previous else {
                    throw SpotError.fault("An account event does not follow the one before it.")
                }
                guard AccountKey.hash(of: event.publicKey) == next else {
                    throw SpotError.fault("An account event is signed by a key that the account never named as its next key.")
                }
            }
            guard let named = event.value(of: Self.nextTag) else { throw SpotError.fault("An account event names no next key.") }
            keys.append(event.publicKey)
            next = named
            previous = event.id
        }
        self.events = events
        self.id = first.id
        self.keys = keys
        self.next = next ?? ""
    }

    public func rotated(to key: AccountKey, vouching releases: [String] = []) throws -> AccountChain {
        guard key.publicKeyHash == next else { throw SpotError.fault("This key is not the next key of the account, so it cannot replace the key.") }
        let tags = [[Self.accountTag, id], ["e", events.last?.id ?? "", "", Self.previousMarker], [Self.nextTag, try key.next().publicKeyHash]]
            + releases.map { [Self.vouchTag, $0] }
        return try AccountChain(events: events + [try NostrEvent.sign(kind: Self.kind, tags: tags, content: "", by: key, at: Self.start, isRepeatable: true)])
    }

    public func holds(_ other: AccountChain) -> Bool {
        events.count >= other.events.count && Array(events.prefix(other.events.count)) == other.events
    }

    public func through(_ index: Int) throws -> AccountChain {
        try AccountChain(events: Array(events.prefix(index + 1)))
    }

    func vouches(_ release: String, over place: Int) -> Bool {
        events.dropFirst(place + 1).contains { $0.tags.contains([Self.vouchTag, release]) }
    }

    public var current: String {
        keys.last ?? ""
    }

    public func place(of publicKey: String) -> Int? {
        keys.lastIndex(of: publicKey)
    }

    public var suffix: String {
        Self.suffix(of: id)
    }

    public static func suffix(of id: String) -> String {
        String(ZBase32.encode(Data(hex: id) ?? Data()).prefix(suffixLength))
    }

    static func isID(_ text: String) -> Bool {
        text.count == 64 && text.allSatisfy { ("0"..."9").contains($0) || ("a"..."f").contains($0) }
    }

    static func account(of event: NostrEvent) -> String {
        event.value(of: accountTag) ?? event.id
    }
}
