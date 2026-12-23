import Foundation

struct OpenMessages {
    private static let shortest: TimeInterval = 86_400
    private static let most = 500

    private let file: KeptFile<[String: OpenMessage]>
    private var byID: [String: OpenMessage] = [:]
    private var delivering: Set<String> = []

    init(file: URL?) {
        self.file = KeptFile(url: file)
    }

    subscript(id: String) -> OpenMessage? {
        byID[id]
    }

    var waiting: [String] {
        byID.filter { $0.value.answer != nil }.map(\.key)
    }

    func answer(in gift: String) -> (id: String, answer: KeptAnswer)? {
        for (id, message) in byID {
            if let answer = message.answer, (try? NostrEvent(line: answer.gift))?.id == gift { return (id, answer) }
        }
        return nil
    }

    func isDelivering(_ version: String) -> Bool {
        delivering.contains(version)
    }

    mutating func read() {
        byID = file.read(or: [:]) ?? [:]
    }

    mutating func begin(_ message: ChannelMessage, expires: Date?, at now: Date) {
        delivering.insert(message.version)
        byID = byID.filter { $0.value.until > now || $0.value.answer != nil }
        let until = [expires, message.waitsUntil, now.addingTimeInterval(Self.shortest)].compactMap(\.self).max() ?? now
        byID[message.id] = OpenMessage(channel: message.channel, version: message.version, until: until, waitsUntil: message.waitsUntil)
        if byID.count > Self.most, let oldest = byID.filter({ $0.value.answer == nil }).min(by: { $0.value.until < $1.value.until }) { byID[oldest.key] = nil }
    }

    mutating func end(_ message: ChannelMessage, isTaken: Bool) {
        delivering.remove(message.version)
        if !isTaken, byID[message.id]?.version == message.version { byID[message.id] = nil }
        write()
    }

    mutating func keep(_ answer: KeptAnswer, to id: String) {
        byID[id]?.answer = answer
        byID[id]?.isAnswered = true
        write()
    }

    mutating func drop(_ answer: KeptAnswer, to id: String) -> Bool {
        guard byID[id]?.answer == answer else { return false }
        byID[id]?.answer = nil
        write()
        return true
    }

    mutating func remove(channel: String) {
        byID = byID.filter { $0.value.channel != channel }
        write()
    }

    private func write() {
        file.write(byID.filter { !delivering.contains($0.value.version) })
    }
}
