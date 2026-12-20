import Foundation

@MainActor
public final class AlertDevice {
    private static let markKey = "alerts.senders"
    private static let every: Duration = .seconds(60)
    private static let tolerance: Duration = .seconds(10)

    private let server: AlertServer
    private let alerts: Alerts
    private let defaults: UserDefaults
    private let clock: RunClock
    private var mark: String?
    private var loop: Task<Void, Never>?
    private var unsent: [String: String] = [:]

    init(server: AlertServer, alerts: Alerts, defaults: UserDefaults, clock: RunClock) {
        self.server = server
        self.alerts = alerts
        self.defaults = defaults
        self.clock = clock
        mark = defaults.string(forKey: Self.markKey)
        alerts.answered = { [weak self] alert, answer in self?.send(answer, to: alert) }
    }

    func start() {
        guard loop == nil, mark != nil else { return }
        loop = Task { [weak self] in await self?.poll() }
    }

    func readNow() {
        guard mark != nil else { return }
        stop()
        start()
    }

    func stop() {
        loop?.cancel()
        loop = nil
    }

    func keep(hasSenders: Bool, of account: String) {
        let next = hasSenders ? account : nil
        guard next != mark else { return start() }
        mark = next
        defaults.set(next, forKey: Self.markKey)
        stop()
        if next == nil { alerts.take(remote: []) } else { start() }
    }

    private func poll() async {
        while !Task.isCancelled {
            guard await read() else {
                if !Task.isCancelled { loop = nil }
                return
            }
            do { try await clock.sleep(Self.every, Self.tolerance) } catch { return }
        }
    }

    private func read() async -> Bool {
        guard let account = await Self.readAccount(of: server), account == mark else {
            mark = nil
            defaults.removeObject(forKey: Self.markKey)
            alerts.take(remote: [])
            return false
        }
        guard let listed = try? await server.alerts(), !Task.isCancelled else { return true }
        let keys = Set(listed.compactMap(\.remote))
        unsent = unsent.filter { keys.contains($0.key) }
        for (key, answer) in unsent { post(answer, to: key) }
        let now = clock.now()
        alerts.take(remote: listed.filter { alert in alert.due > now && alert.remote.map { unsent[$0] == nil } == true })
        return true
    }

    private func send(_ answer: String, to alert: PanelAlert) {
        guard let key = alert.remote else { return }
        unsent[key] = answer
        post(answer, to: key)
    }

    private func post(_ answer: String, to key: String) {
        Task { [weak self, server] in
            guard (try? await server.answer(key, with: answer)) != nil else { return }
            if self?.unsent[key] == answer { self?.unsent.removeValue(forKey: key) }
        }
    }

    @concurrent
    private nonisolated static func readAccount(of server: AlertServer) async -> String? {
        try? server.readAccount()
    }
}
