import Foundation

public struct Release: Equatable, Sendable {
    public struct File: Hashable, Sendable {
        public let path: String
        public let hash: String
        public let size: Int
        public let isExecutable: Bool

        public init(path: String, hash: String, size: Int, isExecutable: Bool) {
            self.path = path
            self.hash = hash
            self.size = size
            self.isExecutable = isExecutable
        }

        public init(path: String, contents: Data, isExecutable: Bool) {
            self.init(path: path, hash: FileHash.name(of: contents), size: contents.count, isExecutable: isExecutable)
        }
    }

    public static let kind = 30063
    static let parentMarker = "parent"
    static let handleTag = "handle"
    static let fileTag = "file"
    static let chopTag = "chop"
    static let authorTag = "author"

    public let event: NostrEvent
    public let spot: String
    public let version: Int
    public let account: String
    public let handle: String?
    public let parent: String?
    public let chop: String?
    public let authors: [String]
    public let files: Set<File>

    public static func sign(
        _ files: [File], spot: String, version: Int, account: String, handle: String?, parent: String?, readme: String,
        chop: String? = nil, authors: [String] = [], by key: AccountKey, at date: Date = Date()
    ) throws -> Release {
        var tags = [["d", "\(spot)@\(version)"], ["i", spot], ["version", String(version)], [AccountChain.accountTag, account]]
        if let handle { tags.append([handleTag, handle]) }
        if let chop { tags.append([chopTag, chop]) }
        if let parent { tags.append(["e", parent, "", parentMarker]) }
        for author in authors { tags.append([authorTag, author]) }
        for file in files.sorted(by: { $0.path < $1.path }) {
            tags.append([fileTag, file.path, file.hash, String(file.size), file.isExecutable ? "755" : "644"])
        }
        return try Release(event: NostrEvent.sign(kind: kind, tags: tags, content: readme, by: key, at: date))
    }

    public init(event: NostrEvent) throws {
        guard event.kind == Self.kind, event.isAuthentic else { throw SpotError.fault("A release does not match its signature.") }
        guard let spot = event.value(of: "i"), let version = event.value(of: "version").flatMap(Int.init), version > 0,
              event.value(of: "d") == "\(spot)@\(version)", let account = event.value(of: AccountChain.accountTag) else {
            throw SpotError.fault("A release does not name its spot, its version and its account.")
        }
        let chop = event.value(of: Self.chopTag)
        guard chop.map(FileHash.isName) != false else { throw SpotError.fault("A release names a chop that Openspot cannot read.") }
        let authors = event.tags.filter { $0.first == Self.authorTag }.map { $0.dropFirst().first ?? "" }
        guard authors.allSatisfy(AccountChain.isID) else { throw SpotError.fault("A release names an author that is not an account ID.") }
        var files = Set<File>()
        for tag in event.tags where tag.first == Self.fileTag {
            guard tag.count >= 5, let size = Int(tag[3]), ["755", "644"].contains(tag[4]), FileHash.isName(tag[2]),
                  SpotPackage.isSafe(entry: tag[1]), files.insert(File(path: tag[1], hash: tag[2], size: size, isExecutable: tag[4] == "755")).inserted else {
                throw SpotError.fault("A release names a file that Openspot cannot read.")
            }
        }
        self.event = event
        self.spot = spot
        self.version = version
        self.account = account
        self.handle = event.value(of: Self.handleTag).flatMap { AccountHandle($0)?.text }
        self.parent = event.event(marked: Self.parentMarker)
        self.chop = chop
        self.authors = authors
        self.files = files
    }

    public var id: String {
        event.id
    }

    public var readme: String {
        event.content
    }
}
