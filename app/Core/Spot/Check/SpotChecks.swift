import Foundation

@MainActor
public final class SpotChecks {
    public typealias Drawing = @Sendable (_ arguments: [String]) async -> String?

    static let pause: Duration = .milliseconds(700)
    private static let drawingLimit: TimeInterval = 30
    private static let atOnce = 3

    private let places: AppPlaces
    private let callers: SpotCallers?
    private let clock: RunClock
    private let draw: Drawing
    private var changed: Set<String> = []
    private var changes = 0
    private var work: Task<Void, Never>?

    init(places: AppPlaces, callers: SpotCallers?, clock: RunClock = RunClock(), draw: @escaping Drawing) {
        self.places = places
        self.callers = callers
        self.clock = clock
        self.draw = draw
    }

    public convenience init(places: AppPlaces, runs: SpotRuns, command: String) {
        self.init(places: places, callers: runs.callers) { arguments in
            do {
                _ = try await ScriptProcess.output(url: URL(fileURLWithPath: command), arguments: ["render", "spot"] + arguments, limit: Self.drawingLimit)
                return nil
            } catch {
                return (error as? SpotError)?.reason ?? error.localizedDescription
            }
        }
    }

    public func take(_ folders: Set<String>) {
        guard !folders.isEmpty else { return }
        changed.formUnion(folders)
        changes += 1
        guard work == nil else { return }
        work = Task { [weak self] in
            await self?.checkEach()
            self?.work = nil
        }
    }

    public func stop() {
        work?.cancel()
    }

    private func checkEach() async {
        while !changed.isEmpty {
            let seen = changes
            guard (try? await clock.sleep(Self.pause, nil)) != nil else { return }
            guard seen == changes else { continue }
            let folders = changed
            changed = []
            for folder in folders.sorted() {
                guard !Task.isCancelled else { return }
                await check(folder)
            }
        }
    }

    private func check(_ folder: String) async {
        let spot = places.spots.url.appendingPathComponent(folder, isDirectory: true)
        let kept = places.check(of: folder)
        guard FileManager.default.fileExists(atPath: spot.path) else {
            try? FileManager.default.removeItem(at: kept)
            return
        }
        guard let hash = try? SpotDigest(ofSpot: spot).hash, KeptCheck(writtenIn: kept)?.hash != hash,
              (try? places.lock.entries())?.contains(where: { $0.hash == hash }) != true else { return }
        let check = SpotCheck(folder: SpotsFolder(url: places.spots.url), only: folder, callers: callers, environment: places.environment)
        let faults = await check.findings().map(\.line)
        var notes = (try? check.notes()) ?? []
        try? FileManager.default.removeItem(at: kept)
        guard !Task.isCancelled, (try? FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)) != nil else { return }
        var pictures: [String] = []
        if faults.isEmpty {
            let wanted = CheckPicture.all(of: check.readScripts())
            let failures = await wanted.answers(atOnce: Self.atOnce) { [draw] in await draw($0.arguments + [kept.appendingPathComponent($0.name).path]) }
            for (picture, failure) in zip(wanted, failures) {
                if let reason = failure ?? nil { notes.append("\(picture.name): \(reason)") } else { pictures.append(picture.name) }
            }
        }
        guard !Task.isCancelled else { return }
        try? KeptCheck(hash: hash, faults: faults, notes: notes, pictures: pictures).write(in: kept)
    }
}
