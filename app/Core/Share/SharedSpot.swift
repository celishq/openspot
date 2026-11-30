import Foundation

public struct SharedSpot: Equatable, Sendable {
    public static let id = "openspot/shared"
    public static let fileView = "openspot:shared-file"
    public static let stampView = "openspot:share-stamp"
    static let fileKind = "sharedfile"
    static let stampKind = "stamp"

    public let file: URL
    let symbol: String
    let fileCount: Int
    let signer: AccountRecord
    let chop: Chop
    var author: StoreSigner?
    var isReady: Bool

    init(file: URL, symbol: String, package: SpotPackage, signer: AccountRecord, chop: Chop = .plain, isReady: Bool = true) {
        self.chop = chop
        self.isReady = isReady
        self.file = file
        self.symbol = symbol
        self.signer = signer
        fileCount = package.ownFiles.count
    }

    public var spot: Spot {
        Spot(
            id: Self.id, name: "Share", url: file.deletingLastPathComponent(), kind: .list, symbol: "paperplane", triggers: .sheet,
            isFound: false, order: .max, host: .shared(self), isOnGrid: false, views: [Self.fileKind: Self.fileView, Self.stampKind: Self.stampView]
        ).builtIn()
    }

    func answer(_ arguments: [String]) throws -> HostAnswer {
        guard let first = arguments.first, ["show", "done", "file", "stamp"].contains(first) else { throw SpotError.failed(1, "This sheet cannot do that.") }
        return HostAnswer(frame: frame)
    }

    private var shownKey: String {
        author?.npub ?? signer.key.npub
    }

    private var shownHandle: String? {
        author == nil ? signer.handle : author?.handle
    }

    private var frame: String {
        let files = fileCount == 1 ? "1 file" : "\(fileCount) files"
        var blocks = [
            RootKey.block([.init(key: "class", value: "gap-0")]),
            ShareSetup.block("box", "head", [("class", "gap-2 px-1.5 pt-3")]),
            ShareSetup.block("text", "heading", [("parent", "head"), ("class", "font-heading"), ("title", isReady ? "Ready to share" : "Preparing to share")]),
            ShareSetup.block("text", "lead", [
                ("parent", "head"), ("class", "font-lead text-secondary"),
                ("title", isReady ? "Drag the file, or paste it." : "Openspot is building the file. This takes about half a minute, once.")
            ]),
            ShareSetup.block("box", "body", [("class", "pt-5")]),
            ShareSetup.block("box", "pack", [("parent", "body"), ("class", "bg-well rounded-card p-3 gap-2")]),
            ShareSetup.block("box", "file-room", [("parent", "pack"), ("class", "py-1")]),
            ShareSetup.block(Self.fileKind, "file", [
                ("parent", "file-room"), ("class", "h-32"), ("grow", "false"), ("title", file.lastPathComponent), ("detail", files), ("icon", symbol)
            ] + (isReady ? [("path", file.path)] : [("working", "true")])),
            ShareSetup.block(Self.stampKind, "stamp", [
                ("parent", "pack"), ("class", "h-28"), ("grow", "false"), ("title", shownHandle.map { "@\($0)" } ?? (author == nil ? "Your key" : "Another key")), ("detail", AccountKey.short(shownKey)),
                ("npub", shownKey), ("label", "signed by")
            ] + (author?.chop ?? chop).fields)
        ]
        blocks.append(ShareSetup.block("box", "end", [("class", "pt-6")]))
        blocks.append(ShareSetup.block("button", "done", [("parent", "end"), ("title", "Done"), ("class", "bg-accent")]))
        return blocks.map(\.text).joined(separator: "\n")
    }
}
