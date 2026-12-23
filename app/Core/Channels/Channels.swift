import Foundation
import Observation

@MainActor
@Observable
public final class Channels {
    private static let longestLinePause: TimeInterval = 60
    private static let longestAnswerPause: TimeInterval = 900
    private static let longestVanishPause: TimeInterval = 3600
    private static let unreachedCode: Int32 = 5

    public private(set) var all: [Channel] = []
    public private(set) var connected: Set<String> = []
    public private(set) var mailDoors: [String: String] = [:]
    @ObservationIgnored var deliver: (ChannelMessage) -> Task<Bool, Never>? = { _ in nil }
    @ObservationIgnored var onLostAnswer: (_ channel: String, _ why: String) -> Void = { _, _ in }
    @ObservationIgnored private let store: ChannelStore
    @ObservationIgnored private let clock: RunClock
    @ObservationIgnored private var open: OpenMessages
    @ObservationIgnored private var answers: [String: Task<Void, Never>] = [:]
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
        open.waiting.forEach(sendAgain)
    }

    public func stop() {
        (Array(lines.values) + vanishes.values + answers.values).forEach { $0.cancel() }
        lines = [:]
        vanishes = [:]
        answers = [:]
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
        if connected.contains(id) { connected.remove(id) }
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

    func answer(_ id: String, version: String? = nil, with text: String, among own: Set<String>? = nil, isOnce: Bool = false) async throws {
        guard let message = open[id], own?.contains(message.channel) ?? true, let channel = channel(message.channel) else {
            throw SpotError.failed(1, "Openspot has no message \(id). Its channel or its time is gone.")
        }
        guard version ?? message.version == message.version else { throw ChannelRefusal("changed") }
        guard message.answer == nil else { throw ChannelRefusal("answered") }
        let gift = try Gift(text, from: channel.key, to: id, answering: message.version, at: clock.now()).event
        if !isOnce { open.keep(answer: gift.line, to: id) }
        do {
            try await ChannelLine(channel: channel, clock: clock).publish(gift)
        } catch let refusal as ChannelRefusal {
            drop(gift, to: id)
            throw refusal
        } catch {
            guard isOnce else { return sendAgain(id) }
            throw SpotError.failed(Self.unreachedCode, "Openspot can't reach \(channel.server), so the answer wasn't sent.")
        }
        drop(gift, to: id)
    }

    private func channel(_ id: String) -> Channel? {
        all.first { $0.id == id }
    }

    private func drop(_ gift: NostrEvent, to id: String) {
        if open[id]?.answer == gift.line { open.keep(answer: nil, to: id) }
    }

    private func sendAgain(_ id: String) {
        guard let message = open[id], let line = message.answer, let gift = try? NostrEvent(line: line), let channel = channel(message.channel) else { return }
        answers[id]?.cancel()
        answers[id] = Task { [weak self, clock] in
            var pause = RetryPause(longest: Self.longestAnswerPause)
            while !Task.isCancelled, self?.open[id]?.answer == line {
                do {
                    if clock.now() >= message.until { throw ChannelRefusal("timeout") }
                    try await ChannelLine(channel: channel, clock: clock).publish(gift)
                    self?.drop(gift, to: id)
                } catch let refusal as ChannelRefusal {
                    guard self?.open[id]?.answer == line else { break }
                    self?.drop(gift, to: id)
                    self?.onLostAnswer(channel.name, refusal.localizedDescription)
                } catch {
                    await pause.wait(clock)
                }
            }
            if !Task.isCancelled { self?.answers[id] = nil }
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
        let ready: @Sendable () async -> Void = { [weak self] in await self?.reached(channel.id) }
        let take: @Sendable (Gift) async -> Task<Bool, Never> = { [weak self] in await self?.take($0, of: channel) ?? Task { false } }
        lines[channel.id] = Task { [weak self, clock] in
            await left?.value
            var pause = RetryPause(longest: Self.longestLinePause)
            while !Task.isCancelled {
                let began = clock.now()
                try? await line.listen(ready: ready, take: take)
                guard !Task.isCancelled else { return }
                self?.mark(channel.id, isConnected: false)
                if clock.now().timeIntervalSince(began) > Self.longestLinePause { pause.reset() }
                await pause.wait(clock)
            }
        }
    }

    private func reached(_ id: String) {
        mark(id, isConnected: true)
        open.waiting.filter { answers[$0] != nil && open[$0]?.channel == id }.forEach(sendAgain)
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
        if open[opened.sender]?.version == id {
            let isTaken = !open.isDelivering(id)
            return Task { isTaken }
        }
        let message = ChannelMessage(opened, version: id, in: channel.id, named: channel.name)
        guard let delivery = deliver(message) else {
            held.insert(channel.id)
            return Task { false }
        }
        if open[message.id]?.answer != nil, !message.isTakenBack { onLostAnswer(channel.name, ChannelRefusal("changed").localizedDescription) }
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
