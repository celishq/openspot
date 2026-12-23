import Foundation
import Observation

@MainActor
@Observable
public final class Channels {
    private static let longestLinePause: TimeInterval = 60
    private static let longestVanishPause: TimeInterval = 3600

    public private(set) var all: [Channel] = []
    public private(set) var connected: Set<String> = []
    public private(set) var mailDoors: [String: String] = [:]
    @ObservationIgnored var deliver: (ChannelMessage) -> Task<Bool, Never>? = { _ in nil }
    @ObservationIgnored var onLostAnswer: (_ channel: String, _ why: String) -> Void = { _, _ in }
    @ObservationIgnored private let store: ChannelStore
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private var open: OpenMessages
    @ObservationIgnored private var sockets: [String: RelaySocket] = [:]
    @ObservationIgnored private var vanishes: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var lines: [String: Task<Void, Never>] = [:]
    @ObservationIgnored private var held: Set<String> = []

    init(store: ChannelStore, file: URL?, clock: RunClock) {
        self.store = store
        open = OpenMessages(file: file)
        self.clock = clock
    }

    public func read() throws {
        all = try store.read()
    }

    public func start() throws {
        open.read()
        try read()
        all.forEach { connect($0) }
        try store.removed().forEach(vanish)
    }

    public func stop() {
        (Array(lines.values) + vanishes.values).forEach { $0.cancel() }
        lines = [:]
        vanishes = [:]
        sockets = [:]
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
        let left = vanishes.removeValue(forKey: channel.id)
        left?.cancel()
        try take(channel, after: left)
    }

    public func change(_ id: String, name: String? = nil, keep: Int? = nil) throws {
        guard let channel = channel(id) else { return }
        try take(channel.with(name: name, keep: keep))
    }

    public func remove(_ id: String) throws {
        guard let channel = channel(id) else { return }
        try store.markRemoved(id)
        all.removeAll { $0.id == id }
        lines.removeValue(forKey: id)?.cancel()
        mark(id, reachedBy: nil)
        open.remove(channel: id)
        vanish(channel)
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

    private func vanish(_ channel: Channel) {
        vanishes[channel.id] = Task { [weak self, clock] in
            var pause = RetryPause(longest: Self.longestVanishPause)
            while !Task.isCancelled {
                do {
                    try await ChannelLine(channel: channel, clock: clock).publish(channel.vanish())
                    guard !Task.isCancelled, let self else { return }
                    try? store.drop(channel.id)
                    return vanishes[channel.id] = nil
                } catch {}
                await pause.wait(clock)
            }
        }
    }

    func answer(_ id: String, version: String? = nil, with text: String, among own: Set<String>? = nil, isQuiet: Bool = false) throws {
        guard let message = open[id], own?.contains(message.channel) ?? true, let channel = channel(message.channel) else {
            throw SpotError.failed(1, "Openspot has no message \(id). Its channel or its time is gone.")
        }
        guard version ?? message.version == message.version else { throw ChannelRefusal("changed") }
        guard !message.isAnswered else { throw ChannelRefusal("answered") }
        let gift = try Gift(text, from: channel.key, to: id, answering: message.version, at: clock.now()).event
        open.keep(KeptAnswer(gift: gift.line, isQuiet: isQuiet), to: id)
        send(id)
    }

    private func channel(_ id: String) -> Channel? {
        all.first { $0.id == id }
    }

    private func sendWaiting(of channel: Channel) {
        for id in open.waiting {
            guard let message = open[id], message.channel == channel.id, let answer = message.answer else { continue }
            if clock.now() < message.answerEnd { send(id) } else { end(answer, to: id, of: channel, refusedFor: ChannelRefusal("timeout")) }
        }
    }

    private func send(_ id: String) {
        guard let message = open[id], let socket = sockets[message.channel], let gift = message.answer.flatMap({ try? NostrEvent(line: $0.gift) }) else { return }
        Task { try? await socket.send(RelayFrame.post(gift)) }
    }

    private func end(gift: String, of channel: Channel, refusedFor why: ChannelRefusal?) {
        guard let (id, answer) = open.answer(in: gift) else { return }
        end(answer, to: id, of: channel, refusedFor: why)
    }

    private func end(_ answer: KeptAnswer, to id: String, of channel: Channel, refusedFor why: ChannelRefusal?) {
        if open.drop(answer, to: id), let why { lose(answer, of: channel, why: why) }
    }

    private func lose(_ answer: KeptAnswer, of channel: Channel, why: ChannelRefusal) {
        if !answer.isQuiet { onLostAnswer(channel.name, why.localizedDescription) }
    }

    private func take(_ channel: Channel, after left: Task<Void, Never>? = nil) throws {
        try store.keep(channel)
        all = try store.read()
        connect(channel, after: left)
    }

    private func connect(_ channel: Channel, after left: Task<Void, Never>? = nil) {
        lines[channel.id]?.cancel()
        let line = ChannelLine(channel: channel, clock: clock)
        let ready: @Sendable (RelaySocket) async -> Void = { [weak self] in await self?.mark(channel.id, reachedBy: $0) }
        let ended: @Sendable (String, ChannelRefusal?) async -> Void = { [weak self] in await self?.end(gift: $0, of: channel, refusedFor: $1) }
        let take: @Sendable (Gift) async -> Task<Bool, Never> = { [weak self] in await self?.take($0, of: channel) ?? Task { false } }
        lines[channel.id] = Task { [weak self, clock] in
            await left?.value
            var pause = RetryPause(longest: Self.longestLinePause)
            while !Task.isCancelled {
                let began = clock.now()
                try? await line.listen(ready: ready, take: take, ended: ended)
                guard !Task.isCancelled else { return }
                self?.mark(channel.id, reachedBy: nil)
                if clock.now().timeIntervalSince(began) > Self.longestLinePause { pause.reset() }
                await pause.wait(clock)
            }
        }
    }

    private func mark(_ id: String, reachedBy socket: RelaySocket?) {
        sockets[id] = socket
        let isConnected = socket != nil
        if connected.contains(id) != isConnected {
            if isConnected { connected.insert(id) } else { connected.remove(id) }
        }
        if let channel = channel(id) { sendWaiting(of: channel) }
    }

    private func take(_ gift: Gift, of channel: Channel) -> Task<Bool, Never> {
        let now = clock.now()
        let id = gift.event.id
        if let end = gift.expiration, end <= now { return Task { true } }
        guard let opened = try? gift.opened(by: channel.key) else { return Task { true } }
        if open[opened.sender]?.version == id {
            let isTaken = !open.isDelivering(id)
            return Task { isTaken }
        }
        let message = ChannelMessage(opened, version: id, in: channel.id, named: channel.name)
        guard let delivery = deliver(message) else {
            held.insert(channel.id)
            return Task { false }
        }
        if let answer = open[message.id]?.answer, !message.isTakenBack { lose(answer, of: channel, why: ChannelRefusal("changed")) }
        open.begin(message, expires: gift.expiration, at: now)
        return Task { [weak self] in
            let isTaken = await delivery.value
            self?.end(message, isTaken: isTaken)
            return isTaken
        }
    }

    private func end(_ message: ChannelMessage, isTaken: Bool) {
        if !isTaken, open[message.id]?.version == message.version { held.insert(message.channel) }
        open.end(message, isTaken: isTaken)
    }
}
