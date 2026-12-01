import Foundation

public struct SpotSample: Identifiable, Equatable, Sendable {
    public static let folderName = "samples"
    public static let fileExtension = "frame"
    static let oldNames = ["sample.frame", "sample.sh"]

    public let id: String
    public let title: String
    public let text: String
    public let frame: Frame

    public static func read(of spot: Spot, count: Int = .max) -> [SpotSample] {
        let kinds = spot.kinds
        return files(beside: spot.url).prefix(count).compactMap { url in
            (try? String(contentsOf: url, encoding: .utf8)).map { SpotSample(id: url.lastPathComponent, title: title(of: url.lastPathComponent), text: $0, frame: Frame(text: $0, kinds: kinds)) }
        }
    }

    public static func named(_ name: String, of spot: Spot) -> SpotSample? {
        read(of: spot).first { $0.id == name || $0.id == "\(name).\(fileExtension)" }
    }

    public static func missing(_ name: String, of spot: Spot) -> String {
        let names = files(beside: spot.url).map { $0.deletingPathExtension().lastPathComponent }
        return names.isEmpty ? "\(spot.name) has no samples. Save a frame in samples/, such as samples/1-full.frame." : "\(spot.name) has no sample \(name). Name one of \(names.joined(separator: ", "))."
    }

    public static func exists(for spot: Spot) -> Bool {
        !files(beside: spot.url).isEmpty
    }

    static func ordered(_ names: [String]) -> [String] {
        names.filter { ($0 as NSString).pathExtension == fileExtension && !$0.contains("/") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func title(of name: String) -> String {
        let stem = (name as NSString).deletingPathExtension.drop { $0.isNumber || $0 == "-" || $0 == "_" || $0 == " " }
        let words = stem.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    static func files(beside file: URL) -> [URL] {
        let folder = file.deletingLastPathComponent().appendingPathComponent(folderName, isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []
        return ordered(names).map { folder.appendingPathComponent($0) }
    }
}
