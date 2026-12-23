import Foundation
import Observation

@MainActor
@Observable
public final class Channels {
    private static let firstPause: TimeInterval = 1
    private static let longestPause: TimeInterval = 60
    private static let longestLeavingPause: TimeInterval = 3600
    private static let shortestOpen: TimeInterval = 86_400
    private static let mostOpen = 500
    private static let unreachedCode: Int32 = 5

    public private(set) var all: [Channel] = []
    public private(set) var connected: Set<String> = []
    public private(set) var mailDoors: [String: String] = [:]
    @ObservationIgnored var deliver: (ChannelMessage) -> Task<Bool, Never>? = { _ in nil }
    @ObservationIgnored private let store: ChannelStore
    @ObservationIgnored private let file: KeptFile<[String: OpenMessage]>
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private var open: [String: OpenMessage] = [:]
    @ObservationIgnored private var delivering: Set<String> = []
    @ObservationIgnored private var leaving: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var lines: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var held: Set<String> = []

    init(store: ChannelStore, file: URL?, clock: RunClock) {
        self.store = store
        self.file = KeptFile(url: file)
        self.clock = clock
    }

    public func read() throws {
        all = try store.read()
    }

    public func start() throws {
        open = file.read(or: [:]) ?? [:]
        try read()
        all.forEach { connect($0) }
        try store.leaving().forEach(leave)
    }

    public func stop() {
        (Array(lines.values) + leaving.values).forEach { $0.cancel() }
        lines = [:]
        leaving = [:]
        connected = []
    }

    func take(_ change: ChannelChange) {
        switch change {
        case .wake: lines.keys.compactMap { id in all.first { $0.id == id } }.forEach { connect($0) }
        case .takers: offerHeld()
        }
    }

    private func offerHeld() {
        guard !held.isEmpty else { return }
        let channels = all.filter { held.contains($0.id) }
        held = []
        channels.forEach { connect($0) }
    }

    public func add(named name: String, server: String, keep: Int = Channel.usualKeep) async throws -> Channel {
        let channel = Channel(key: try AccountKey.random(), name: name, server: server, keep: keep)
        do {
            try await ChannelLine(channel: channel, clock: clock).publish(channel.card())
        } catch {
            throw SpotError.failed(1, "Openspot made no channel, because \(server) didn't take it. \((error as? SpotError)?.reason ?? error.localizedDescription)")
        }
        try take(channel)
        return channel
    }

    func bring(back channel: Channel) throws {
        let left = leaving.removeValue(forKey: channel.id)
        left?.cancel()
        try take(channel, after: left)
    }

    public func change(_ id: String, name: String? = nil, keep: Int? = nil) throws {
        guard let channel = all.first(where: { $0.id == id }) else { return }
        try take(channel.with(name: name, keep: keep))
    }

    public func remove(_ id: String) throws {
        guard let channel = all.first(where: { $0.id == id }) else { return }
        try store.leave(id)
        all.removeAll { $0.id == id }
        lines.removeValue(forKey: id)?.cancel()
        if connected.contains(id) { connected.remove(id) }
        open = open.filter { $0.value.channel != id }
        writeOpen()
        leave(channel)
    }

    func removeAll() async {
        let gone = all.map { channel in Task { [clock] in try? await ChannelLine(channel: channel, clock: clock).publish(channel.vanish()) } }
        for task in gone { await task.value }
    }

    public func readMailDoor(of server: String, through fetch: Fetch) async {
        let answer = await fetch.configuration.withSession {
            await fetch.answer("\(server)/channels", method: "GET", headers: [:], body: nil, in: $0)
        }
        guard case .answered(200, _, _, let body) = answer else { return }
        let door = TextBlock.blocks(in: body).first?.value("mail").flatMap { $0.wholeMatch(of: /[\w.-]+@[\w.-]+/) == nil ? nil : $0 }
        if mailDoors[server] != door { mailDoors[server] = door }
    }

    private func leave(_ channel: Channel) {
        leaving[channel.id] = Task { [weak self, clock] in
            var pause = Self.firstPause
            while !Task.isCancelled {
                do {
                    try await ChannelLine(channel: channel, clock: clock).publish(channel.vanish())
                    guard !Task.isCancelled, let self else { return }
                    try? store.remove(channel.id)
                    return leaving[channel.id] = nil
                } catch {}
                try? await clock.sleep(.seconds(pause), .seconds(pause / 4))
                pause = min(pause * 2, Self.longestLeavingPause)
            }
        }
    }

    func answer(_ id: String, version: String? = nil, with text: String, among own: Set<String>? = nil) async throws {
        guard let message = open[id], own?.contains(message.channel) ?? true, let channel = all.first(where: { $0.id == message.channel }) else {
            throw SpotError.failed(1, "Openspot has no message \(id). Its channel or its time is gone.")
        }
        guard version ?? message.gift == message.gift else { throw ChannelRefusal("changed") }
        let gift = try Gift(text, from: channel.key, to: id, answering: message.gift, at: clock.now())
        do {
            try await ChannelLine(channel: channel, clock: clock).publish(gift.event)
        } catch let refusal as ChannelRefusal {
            throw refusal
        } catch {
            throw SpotError.failed(Self.unreachedCode, "Openspot can't reach \(channel.server), so the answer wasn't sent.")
        }
    }

    private func take(_ channel: Channel, after left: Task<Void, Never>? = nil) throws {
        try store.keep(channel)
        all = try store.read()
        connect(channel, after: left)
    }

    private func connect(_ channel: Channel, after left: Task<Void, Never>? = nil) {
        lines[channel.id]?.cancel()
        let line = ChannelLine(channel: channel, clock: clock)
        let ready: @Sendable () async -> Void = { [weak self] in await self?.mark(channel.id, isConnected: true) }
        let take: @Sendable (Gift) async -> Task<Bool, Never> = { [weak self] in await self?.take($0, of: channel) ?? Task { false } }
        lines[channel.id] = Task { [weak self, clock] in
            await left?.value
            var pause = Self.firstPause
            while !Task.isCancelled {
                let began = clock.now()
                try? await line.listen(ready: ready, take: take)
                guard !Task.isCancelled else { return }
                self?.mark(channel.id, isConnected: false)
                if clock.now().timeIntervalSince(began) > Self.longestPause { pause = Self.firstPause }
                try? await clock.sleep(.seconds(pause), .seconds(pause / 4))
                pause = min(pause * 2, Self.longestPause)
            }
        }
    }

    private func mark(_ id: String, isConnected: Bool) {
        guard connected.contains(id) != isConnected else { return }
        if isConnected { connected.insert(id) } else { connected.remove(id) }
    }

    private func take(_ gift: Gift, of channel: Channel) -> Task<Bool, Never> {
        let now = clock.now()
        let id = gift.event.id
        if let end = gift.expiration, end <= now { return Task { true } }
        guard let opened = try? gift.opened(by: channel.key) else { return Task { true } }
        if open[opened.sender]?.gift == id {
            let isTaken = !delivering.contains(id)
            return Task { isTaken }
        }
        let message = ChannelMessage(opened, version: id, in: channel.id, named: channel.name, expires: gift.expiration)
        guard let delivery = deliver(message) else {
            held.insert(channel.id)
            return Task { false }
        }
        delivering.insert(id)
        open = open.filter { $0.value.until > now }
        let until = [gift.expiration, message.waitsUntil, now.addingTimeInterval(Self.shortestOpen)].compactMap(\.self).max() ?? now
        open[opened.sender] = OpenMessage(channel: channel.id, gift: id, until: until)
        if open.count > Self.mostOpen, let oldest = open.min(by: { $0.value.until < $1.value.until }) { open[oldest.key] = nil }
        return Task { [weak self] in
            let isTaken = await delivery.value
            self?.end(id, of: opened.sender, in: channel.id, isTaken: isTaken)
            return isTaken
        }
    }

    private func end(_ gift: String, of sender: String, in channel: String, isTaken: Bool) {
        delivering.remove(gift)
        if !isTaken, open[sender]?.gift == gift {
            open[sender] = nil
            held.insert(channel)
        }
        writeOpen()
    }

    private func writeOpen() {
        file.write(open.filter { !delivering.contains($0.value.gift) })
    }
}
