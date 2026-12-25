import Foundation

struct SpotReport: Codable, Equatable {
    static let folderName = "checks"
    private static let name = "report.json"

    let hash: String
    let faults: [String]
    let notes: [String]
    let pictures: [String]

    static func folder(of name: String, in places: AppPlaces) -> URL {
        places.configFolder.appendingPathComponent(folderName, isDirectory: true).appendingPathComponent(name, isDirectory: true)
    }

    static func hash(of folder: URL) throws -> String {
        try SpotDigest(walking: [folder.lastPathComponent], in: folder.deletingLastPathComponent()).hash
    }

    init(hash: String, faults: [String], notes: [String], pictures: [String]) {
        self.hash = hash
        self.faults = faults
        self.notes = notes
        self.pictures = pictures
    }

    init?(writtenIn folder: URL) {
        guard let data = try? Data(contentsOf: folder.appendingPathComponent(Self.name)), let report = try? JSONDecoder().decode(SpotReport.self, from: data) else { return nil }
        self = report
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
}
