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
    var signer: Signer
    var isOwn = true
    var isReady: Bool

    init(file: URL, symbol: String, package: SpotPackage, signer: Signer, isReady: Bool = true) {
        self.isReady = isReady
        self.file = file
        self.symbol = symbol
        self.signer = signer
        fileCount = package.files.count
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

    private var frame: String {
        let files = fileCount == 1 ? "1 file" : "\(fileCount) files"
        var blocks = [
            RootKey.block([.init(key: "class", value: "gap-0")]),
            TextBlock("box", "head", [("class", "gap-2 px-1.5 pt-3")]),
            TextBlock("text", "heading", [("parent", "head"), ("class", "font-heading"), ("title", isReady ? "Ready to share" : "Preparing to share")]),
            TextBlock("text", "lead", [
                ("parent", "head"), ("class", "font-lead text-secondary"),
                ("title", isReady ? "Drag the file, or paste it." : "Openspot is building the file. This takes about half a minute, once.")
            ]),
            TextBlock("box", "body", [("class", "pt-5")]),
            TextBlock("box", "pack", [("parent", "body"), ("class", "bg-well rounded-card p-3 gap-2")]),
            TextBlock("box", "file-room", [("parent", "pack"), ("class", "py-1")]),
            TextBlock(Self.fileKind, "file", [
                ("parent", "file-room"), ("class", "h-32"), ("grow", "false"), ("title", file.lastPathComponent), ("detail", files), ("icon", symbol)
            ] + (isReady ? [("path", file.path)] : [("working", "true")])),
            TextBlock(Self.stampKind, "stamp", [
                ("parent", "pack"), ("class", "h-28"), ("grow", "false"), ("title", signer.handle.map { "@\($0)" } ?? (isOwn ? "Your key" : "Another key")), ("detail", signer.short),
                ("account", signer.account), ("label", "signed by")
            ] + signer.chop.fields)
        ]
        blocks.append(TextBlock("box", "end", [("class", "pt-6")]))
        blocks.append(TextBlock("button", "done", [("parent", "end"), ("title", "Done"), ("class", "bg-accent")]))
        return blocks.map(\.text).joined(separator: "\n")
    }
}
