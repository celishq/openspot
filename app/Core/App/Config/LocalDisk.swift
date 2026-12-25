import Foundation

public struct LocalDisk: ConfigDisk {
    public init() {}

    public func read(_ url: URL) throws -> String? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        return try String(contentsOf: url, encoding: .utf8)
    }

    public func write(_ text: String, to url: URL) throws {
        try text.write(to: Self.target(of: url), atomically: true, encoding: .utf8)
    }

    public func readStamp(of url: URL) -> String {
        guard let values = try? FileManager.default.attributesOfItem(atPath: Self.target(of: url).path) else { return "" }
        let date = (values[.modificationDate] as? Date)?.timeIntervalSince1970 ?? 0
        return "\(values[.systemFileNumber] ?? 0) \(date) \(values[.size] ?? 0)"
    }

    private static func target(of url: URL) -> URL {
        var target = url
        for _ in 0..<MAXSYMLINKS {
            guard let next = try? FileManager.default.destinationOfSymbolicLink(atPath: target.path) else { break }
            target = URL(fileURLWithPath: next, relativeTo: target.deletingLastPathComponent()).absoluteURL
        }
        return target
    }
}
