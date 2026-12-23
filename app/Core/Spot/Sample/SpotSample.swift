import Foundation

public struct SpotSample: Identifiable, Equatable, Sendable {
    public static let folderName = "samples"
    public static let fileExtension = "frame"
    static let oldNames = ["sample.frame", "sample.sh"]

    public let id: String
    public let title: String
    public let text: String
    public let frame: Frame
    public let sizes: [SampleSize]

    public init(id: String, title: String, text: String, frame: Frame) {
        self.id = id
        self.title = title
        self.text = text
        self.frame = frame
        let hasSheet = !frame.items.isEmpty || !SheetParts(output: frame).parts.isEmpty
        sizes = SpotSize.all.filter(frame.face.draws).map(SampleSize.card) + (hasSheet ? [.sheet] : [])
    }

    public static func read(in folder: URL, kinds: [BlockKind] = BlockKind.all, count: Int = .max) -> [SpotSample] {
        files(in: folder).prefix(count).compactMap { url in
            (try? String(contentsOf: url, encoding: .utf8)).map { SpotSample(id: url.lastPathComponent, title: title(of: url.lastPathComponent), text: $0, frame: Frame(text: placing($0, in: folder), kinds: kinds, pictures: .anySite)) }
        }
    }

    private static func placing(_ text: String, in folder: URL) -> String {
        text.components(separatedBy: "\n").map { line in
            guard let key = ["value=", "icon="].first(where: line.hasPrefix) else { return line }
            let path = line.dropFirst(key.count)
            guard path.contains("/"), SpotPackage.isSafe(entry: String(path)) else { return line }
            let file = folder.appendingPathComponent(String(path))
            return FileManager.default.fileExists(atPath: file.path) ? key + file.path : line
        }.joined(separator: "\n")
    }

    public static func named(_ name: String, of spot: Spot) -> SpotSample? {
        read(in: spot.folder, kinds: spot.kinds).first { $0.isNamed(name) }
    }

    public func isNamed(_ name: String) -> Bool {
        id == name || id == "\(name).\(Self.fileExtension)"
    }

    public static func missing(_ name: String, of spot: Spot) -> String {
        let names = files(in: spot.folder).map { $0.deletingPathExtension().lastPathComponent }
        return names.isEmpty ? "\(spot.name) has no samples. Save a frame in samples/, such as samples/1-full.frame." : "\(spot.name) has no sample \(name). Name one of \(names.joined(separator: ", "))."
    }

    public static func exists(in folder: URL) -> Bool {
        !files(in: folder).isEmpty
    }

    static func ordered(_ names: [String]) -> [String] {
        names.filter { ($0 as NSString).pathExtension == fileExtension && !$0.contains("/") }.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    static func title(of name: String) -> String {
        let stem = (name as NSString).deletingPathExtension.drop { $0.isNumber || $0 == "-" || $0 == "_" || $0 == " " }
        let words = stem.replacingOccurrences(of: "-", with: " ").replacingOccurrences(of: "_", with: " ")
        return words.prefix(1).uppercased() + words.dropFirst()
    }

    static func files(in folder: URL) -> [URL] {
        let samples = folder.appendingPathComponent(folderName, isDirectory: true)
        let names = (try? FileManager.default.contentsOfDirectory(atPath: samples.path)) ?? []
        return ordered(names).map { samples.appendingPathComponent($0) }
    }
}
