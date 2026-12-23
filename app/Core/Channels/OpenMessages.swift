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

    func isDelivering(_ version: String) -> Bool {
        delivering.contains(version)
    }

    mutating func read() {
        byID = file.read(or: [:]) ?? [:]
    }

    mutating func begin(_ message: ChannelMessage, expires: Date?, at now: Date) {
        delivering.insert(message.version)
        byID = byID.filter { $0.value.until > now }
        let until = [expires, message.waitsUntil, now.addingTimeInterval(Self.shortest)].compactMap(\.self).max() ?? now
        byID[message.id] = OpenMessage(channel: message.channel, version: message.version, until: until)
        if byID.count > Self.most, let oldest = byID.min(by: { $0.value.until < $1.value.until }) { byID[oldest.key] = nil }
    }

    mutating func end(_ message: ChannelMessage, isTaken: Bool) {
        delivering.remove(message.version)
        if !isTaken, byID[message.id]?.version == message.version { byID[message.id] = nil }
        write()
    }

    mutating func keep(answer: String?, to id: String) {
        guard byID[id] != nil, byID[id]?.answer != answer else { return }
        byID[id]?.answer = answer
        write()
    }

    mutating func remove(channel: String) {
        byID = byID.filter { $0.value.channel != channel }
        write()
    }

    private func write() {
        file.write(byID.filter { !delivering.contains($0.value.version) })
    }
}
