import Foundation

struct KeptCheck: Codable, Equatable {
    private static let name = "check.json"
    private static let look: Duration = .milliseconds(300)

    let hash: String
    let faults: [String]
    let notes: [String]
    let pictures: [String]

    init(hash: String, faults: [String], notes: [String], pictures: [String]) {
        self.hash = hash
        self.faults = faults
        self.notes = notes
        self.pictures = pictures
    }

    init?(writtenIn folder: URL) {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(Self.name)), let kept = try? JSONDecoder().decode(KeptCheck.self, from: data) else { return nil }
        self = kept
    }

    func write(in folder: URL) throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        try encoder.encode(self).write(to: folder.appendingPathComponent(Self.name), options: .atomic)
    }

    func text(in folder: URL) -> String {
        let lines = (faults.isEmpty ? ["No faults."] : faults) + notes + pictures.map { "Picture: \(folder.appendingPathComponent($0).path)" }
        return lines.map { $0 + "\n" }.joined()
    }

    static func awaited(of id: String, in places: AppPlaces, limit: TimeInterval = 90, clock: RunClock = RunClock()) async throws -> (check: KeptCheck, folder: URL) {
        guard let spot = places.spots.readFolder(of: SpotID(id).name) else {
            throw SpotError.failed(1, "Openspot has no spot \(id) in \(places.spots.url.path).")
        }
        let folder = places.check(of: spot.lastPathComponent)
        let start = clock.now()
        while true {
            if let digest = try? SpotDigest(ofSpot: spot), let kept = KeptCheck(writtenIn: folder), kept.hash == digest.hash { return (kept, folder) }
            guard clock.now().timeIntervalSince(lastChange(in: spot)) < limit, clock.now().timeIntervalSince(start) < limit else {
                throw SpotError.failed(5, "Openspot has not checked \(id). It checks a spot when one of its files changes, so open Openspot, save a file of the spot, then run this again.")
            }
            try await clock.sleep(look, nil)
        }
    }

    private static func lastChange(in spot: URL) -> Date {
        let files = [spot] + ((FileManager.default.enumerator(at: spot, includingPropertiesForKeys: [.attributeModificationDateKey])?.compactMap { $0 as? URL }) ?? [])
        return files.compactMap { try? $0.resourceValues(forKeys: [.attributeModificationDateKey]).attributeModificationDate }.max() ?? .distantPast
    }
}
