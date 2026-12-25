import Foundation

@MainActor
public final class SpotReports {
    public typealias Drawing = @Sendable (_ arguments: [String]) async -> String?

    static let pause: Duration = .milliseconds(700)
    private static let drawingLimit: TimeInterval = 30
    private static let width = 3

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
        let kept = SpotReport.folder(of: SpotID(path: folder).name, in: places)
        guard FileManager.default.fileExists(atPath: spot.path) else {
            try? FileManager.default.removeItem(at: kept)
            return
        }
        guard let hash = try? SpotReport.hash(of: spot), SpotReport(writtenIn: kept)?.hash != hash,
              (try? places.lock.entries())?.contains(where: { $0.hash == hash }) != true else { return }
        let check = SpotCheck(folder: SpotsFolder(url: places.spots.url), only: folder, callers: callers, environment: places.environment)
        let faults = await check.findings().map(\.line)
        var notes = (try? check.notes()) ?? []
        try? FileManager.default.removeItem(at: kept)
        guard !Task.isCancelled, (try? FileManager.default.createDirectory(at: kept, withIntermediateDirectories: true)) != nil else { return }
        var pictures: [String] = []
        if faults.isEmpty {
            for (picture, fault) in await drawn(Self.drawings(of: check.readScripts()), in: kept) {
                if let fault { notes.append("\(picture): \(fault)") } else { pictures.append(picture) }
            }
        }
        guard !Task.isCancelled else { return }
        try? SpotReport(hash: hash, faults: faults, notes: notes, pictures: pictures).write(in: kept)
    }

    private static func drawings(of scripts: [Spot]) -> [(name: String, arguments: [String])] {
        scripts.flatMap { script -> [(String, [String])] in
            let stem = SpotID(script.id).script
            let own = [("\(stem)-card.png", [script.id, "--card", "wide"])] + (script.hasSheet ? [("\(stem)-sheet.png", [script.id])] : [])
            guard SpotID(script.id).name == stem else { return own }
            return own + SpotSample.read(in: script.folder, kinds: script.kinds).flatMap { sample in
                let name = (sample.id as NSString).deletingPathExtension
                return sample.sizes.map { size in
                    switch size {
                    case .card(let card): ("sample-\(name)-\(card.name).png", [script.id, "--sample", name, "--card", card.name])
                    case .sheet: ("sample-\(name)-sheet.png", [script.id, "--sample", name])
                    }
                }
            }
        }
    }

    private func drawn(_ drawings: [(name: String, arguments: [String])], in folder: URL) async -> [(String, String?)] {
        await withTaskGroup(of: (Int, String?).self) { [draw] group in
            var faults = [String?](repeating: nil, count: drawings.count)
            var next = 0
            func add() {
                guard next < drawings.count, !Task.isCancelled else { return }
                let (index, drawing) = (next, drawings[next])
                group.addTask { (index, await draw(drawing.arguments + [folder.appendingPathComponent(drawing.name).path])) }
                next += 1
            }
            for _ in 0..<Self.width { add() }
            while let (index, fault) = await group.next() {
                faults[index] = fault
                add()
            }
            return zip(drawings, faults).map { ($0.name, $1) }
        }
    }
}
