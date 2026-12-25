import Foundation

public struct SpotRevision: Comparable, Hashable, Sendable {
    static let hashLength = 7
    private static let dateFormat = "yyyy-MM-dd'T'HH:mm'Z'"

    public let date: Date
    public let hash: String

    public init(date: Date, hash: String) {
        self.date = Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded(.down) * 60)
        self.hash = hash
    }

    public init?(text: String) {
        guard let cut = text.lastIndex(of: "-") else { return nil }
        let hash = String(text[text.index(after: cut)...])
        guard hash.count == Self.hashLength, hash.allSatisfy(\.isHexDigit), let date = Self.formatter().date(from: String(text[..<cut])) else { return nil }
        self.init(date: date, hash: hash)
    }

    public init(of spot: URL) throws {
        let files = try Self.files(of: spot).written
        let proof = SpotProof(installedIn: spot)
        let release = proof.flatMap { proof in (try? SpotPackage(contentsOf: spot)).flatMap { (try? proof.check($0.releaseFiles)) == nil ? nil : proof.last } }
        let date = try release.map { Date(timeIntervalSince1970: TimeInterval($0.event.createdAt)) } ?? files.files.map { file in
            try FileManager.default.attributesOfItem(atPath: spot.appendingPathComponent(file.path).path)[.modificationDate] as? Date ?? .distantPast
        }.max() ?? .distantPast
        self.init(date: date, hash: Self.hash(of: files))
    }

    static func files(of spot: URL) throws -> SpotDigest {
        let walked = try SpotDigest(walking: [spot.lastPathComponent], in: spot.deletingLastPathComponent())
        return SpotDigest(walked.files.map { file in
            Release.File(path: String(file.path.dropFirst(spot.lastPathComponent.count + 1)), hash: file.hash, size: file.size, isExecutable: file.isExecutable)
        })
    }

    static func hash(of files: SpotDigest) -> String {
        String(files.written.hash.prefix(hashLength))
    }

    public var text: String {
        "\(Self.formatter().string(from: date))-\(hash)"
    }

    public func day(now: Date) -> String {
        date.day(now: now)
    }

    public func updatedLine(now: Date) -> String {
        "Updated \(day(now: now))"
    }

    public static func < (one: SpotRevision, other: SpotRevision) -> Bool {
        one.text < other.text
    }

    init(of release: Release) {
        self.init(date: Date(timeIntervalSince1970: TimeInterval(release.event.createdAt)), hash: Self.hash(of: SpotDigest(Array(release.files))))
    }

    private static func formatter() -> DateFormatter {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(identifier: "UTC")
        formatter.dateFormat = dateFormat
        return formatter
    }
}
