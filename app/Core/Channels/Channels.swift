import Foundation
import Observation

@MainActor
@Observable
public final class Channels {
    private static let firstPause: TimeInterval = 1
    private static let longestPause: TimeInterval = 60
    private static let mostOpen = 500
    private static let unreachedCode: Int32 = 5

    public private(set) var all: [Channel] = []
    public private(set) var connected: Set<String> = []
    @ObservationIgnored var deliver: (ChannelMessage) -> Bool = { _ in false }
    @ObservationIgnored private let store: ChannelStore
    @ObservationIgnored private let file: KeptFile<[String: OpenMessage]>
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private var open: [String: OpenMessage] = [:]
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
        all.forEach(connect)
    }

    public func stop() {
        lines.values.forEach { $0.cancel() }
        lines = [:]
        connected = []
    }

    func take(_ change: ChannelChange) {
        switch change {
        case .wake: lines.keys.compactMap { id in all.first { $0.id == id } }.forEach(connect)
        case .takers: offerHeld()
        }
    }

    private func offerHeld() {
        guard !held.isEmpty else { return }
        let channels = all.filter { held.contains($0.id) }
        held = []
        channels.forEach(connect)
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
        try take(channel)
    }

    public func change(_ id: String, name: String? = nil, keep: Int? = nil) throws {
        guard let channel = all.first(where: { $0.id == id }) else { return }
        try take(channel.with(name: name, keep: keep))
    }

    public func remove(_ id: String) throws {
        guard let channel = all.first(where: { $0.id == id }) else { return }
        try store.remove(id)
        all.removeAll { $0.id == id }
        lines.removeValue(forKey: id)?.cancel()
        if connected.contains(id) { connected.remove(id) }
        open = open.filter { $0.value.channel != id }
        file.write(open)
        let line = ChannelLine(channel: channel, clock: clock)
        Task { try? await line.publish(channel.vanish()) }
    }

    func answer(_ id: String, with text: String, among own: Set<String>? = nil) async throws {
        guard let message = open[id], own?.contains(message.channel) ?? true, let channel = all.first(where: { $0.id == message.channel }) else {
            throw SpotError.failed(1, "Openspot has no message \(id). Its channel or its time is gone.")
        }
        let gift = try Gift(text, from: channel.key, to: id, answering: message.gift, at: clock.now())
        do {
            try await ChannelLine(channel: channel, clock: clock).publish(gift.event)
        } catch let refusal as ChannelRefusal {
            throw refusal
        } catch {
            throw SpotError.failed(Self.unreachedCode, "Openspot can't reach \(channel.server), so the answer wasn't sent.")
        }
    }

    private func take(_ channel: Channel) throws {
        try store.keep(channel)
        all = try store.read()
        connect(channel)
    }

    private func connect(_ channel: Channel) {
        lines[channel.id]?.cancel()
        let line = ChannelLine(channel: channel, clock: clock)
        let ready: @Sendable () async -> Void = { [weak self] in await self?.mark(channel.id, isConnected: true) }
        let take: @Sendable (Gift) async -> Bool = { [weak self] in await self?.take($0, of: channel) ?? false }
        lines[channel.id] = Task { [weak self, clock] in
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

    private func take(_ gift: Gift, of channel: Channel) -> Bool {
        let now = clock.now()
        if let end = gift.expiration, end <= now { return true }
        guard let opened = try? gift.opened(by: channel.key) else { return true }
        if open[opened.sender]?.gift == gift.event.id { return true }
        guard deliver(ChannelMessage(opened, in: channel.id, named: channel.name, expires: gift.expiration)) else {
            held.insert(channel.id)
            return false
        }
        open = open.filter { $0.value.until > now }
        open[opened.sender] = OpenMessage(channel: channel.id, gift: gift.event.id, until: gift.expiration ?? now.addingTimeInterval(TimeInterval(channel.keep)))
        if open.count > Self.mostOpen, let oldest = open.min(by: { $0.value.until < $1.value.until }) { open[oldest.key] = nil }
        file.write(open)
        return true
    }
}
