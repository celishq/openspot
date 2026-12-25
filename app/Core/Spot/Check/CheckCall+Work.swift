import Foundation

extension CheckCall {
    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .sheet:
            return { [stdin = context.stdin] in
                let faults = FrameCheck(text: await stdin.text()).sheetFaults
                let text = faults.map { $0 + "\n" }.joined() + (faults.isEmpty ? "No faults.\n" : "\(faults.count) faults.\n")
                return CommandAnswer(output: text, code: faults.isEmpty ? 0 : 1)
            }
        case .spot(let id):
            return { [places = context.places] in
                do {
                    let (report, folder) = try await Self.report(of: id, in: places)
                    return CommandAnswer(output: report.text(in: folder), code: report.faults.isEmpty ? 0 : 1)
                } catch {
                    return CommandAnswer(failure: error)
                }
            }
        case .folder(let path, let form):
            return { [places = context.places, place = context.folder, callers = context.runs?.callers, environment = context.runs?.environment ?? ProcessInfo.processInfo.environment] in
                let folder = path.map { SpotsFolder(url: URL(fileURLWithPath: $0, isDirectory: true, relativeTo: place).absoluteURL) } ?? places.spots
                let check = SpotCheck(folder: folder, callers: callers, environment: environment)
                let findings = await check.findings()
                let notes = ((try? check.notes()) ?? []).map { $0 + "\n" }.joined()
                return CommandAnswer(output: (try? form.text(of: findings)) ?? "", errors: notes, code: findings.isEmpty ? 0 : 1)
            }
        }
    }

    static func report(of id: String, in places: AppPlaces, limit: TimeInterval = 90, clock: RunClock = RunClock()) async throws -> (SpotReport, URL) {
        let name = SpotID(id).name
        guard let spot = places.spots.readFolder(of: name) else {
            throw SpotError.failed(1, "Openspot has no spot \(id) in \(places.spots.url.path).")
        }
        let folder = SpotReport.folder(of: SpotID(path: spot.lastPathComponent).name, in: places)
        let start = clock.now()
        while true {
            if let hash = try? SpotReport.hash(of: spot), let report = SpotReport(writtenIn: folder), report.hash == hash { return (report, folder) }
            guard clock.now().timeIntervalSince(lastChange(in: spot)) < limit, clock.now().timeIntervalSince(start) < limit else {
                throw SpotError.failed(5, "Openspot has not checked \(id). It checks a spot when one of its files changes, so open Openspot, save a file of the spot, then run this again.")
            }
            try await clock.sleep(.milliseconds(300), nil)
        }
    }

    private static func lastChange(in spot: URL) -> Date {
        let files = [spot] + ((FileManager.default.enumerator(at: spot, includingPropertiesForKeys: [.attributeModificationDateKey])?.compactMap { $0 as? URL }) ?? [])
        return files.compactMap { try? $0.resourceValues(forKeys: [.attributeModificationDateKey]).attributeModificationDate }.max() ?? .distantPast
    }
}
