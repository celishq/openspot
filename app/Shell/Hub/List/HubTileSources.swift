import Observation
import OpenspotCore

@MainActor
@Observable
final class HubTileSources {
    private static let keptTimes = 256

    private(set) var times: [String: Double] = [:]
    @ObservationIgnored private var watches: [String: Task<Void, Never>] = [:]

    func follow(_ paths: Set<String>) {
        for (path, watch) in watches where !paths.contains(path) {
            watch.cancel()
            watches[path] = nil
        }
        for path in paths where watches[path] == nil { watches[path] = watch(path) }
        guard times.count > Self.keptTimes else { return }
        times = times.filter { paths.contains($0.key) }
    }

    private func watch(_ path: String) -> Task<Void, Never> {
        Task { [weak self] in
            let file = PictureFile(path: path)
            let changes = file.changes
            let first = await Task.detached(priority: .utility) { file.changed }.value
            guard !Task.isCancelled else { return }
            self?.take(first, of: path)
            for await changed in changes { self?.take(changed, of: path) }
        }
    }

    private func take(_ time: Double?, of path: String) {
        guard times[path] != time else { return }
        times[path] = time
    }
}
