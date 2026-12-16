import Foundation

public struct SharedSpot: Equatable, Sendable {
    public static let id = "openspot/shared"
    public static let fileView = "openspot:shared-file"
    public static let stampView = "openspot:share-stamp"
    static let fileKind = "sharedfile"
    static let stampKind = "stamp"

    public let file: URL
    let symbol: String
    var fileCount: Int?
    var author: Author
    let owner: AccountStatus?
    var isReady = false
    var package: SpotPackage?
    var publication: Publication?

    init(file: URL, symbol: String, author: Author, owner: AccountStatus? = nil) {
        self.file = file
        self.symbol = symbol
        self.author = author
        self.owner = owner
    }

    public var spot: Spot {
        Spot(
            id: Self.id, name: "Share", url: file.deletingLastPathComponent(), kind: .list, symbol: "paperplane", triggers: .sheet,
            isFound: false, order: .max, host: .shared(self), isOnPanel: false, views: [Self.fileKind: Self.fileView, Self.stampKind: Self.stampView]
        ).builtIn()
    }

    func answer(_ arguments: [String]) async throws -> HostAnswer {
        guard let first = arguments.first, ["show", "done", "file", "stamp", "publish"].contains(first) else { throw SpotError.failed(1, "This sheet cannot do that.") }
        guard first == "publish", let package, let publication else { return HostAnswer(frame: frame) }
        do {
            let said = try await publication.publish(package, to: publication.places.defaultStore(in: publication.places.config.read()))
            return HostAnswer(frame: frame, effects: [.toast(ToastNote(words: said.trimmingCharacters(in: .newlines)))])
        } catch {
            return HostAnswer(frame: frame, effects: [.toast(.failure("Openspot didn't publish it. \(SpotsModel.reason(error))"))])
        }
    }

    private var frame: String {
        let files = fileCount.map { $0 == 1 ? "1 file" : "\($0) files" }
        var blocks = [
            RootKey.block([.init(key: "class", value: "gap-0")]),
            TextBlock("box", "head", [("class", "gap-2 px-1.5 pt-3")]),
            TextBlock("text", "heading", [("parent", "head"), ("class", "font-heading"), ("value", isReady ? "Ready to share" : "Preparing to share")]),
            TextBlock("text", "lead", [
                ("parent", "head"), ("class", "font-subheading text-secondary"),
                ("value", isReady ? "Drag the file, or paste it." : "Openspot is making the file. A spot with a view takes about half a minute the first time.")
            ]),
            TextBlock("box", "body", [("class", "pt-5")]),
            TextBlock("box", "pack", [("parent", "body"), ("class", "bg-inset rounded-card p-3 gap-2")]),
            TextBlock("box", "file-room", [("parent", "pack"), ("class", "py-1")]),
            TextBlock(Self.fileKind, "file", [
                ("parent", "file-room"), ("class", "h-32"), ("title", file.lastPathComponent), ("icon", symbol)
            ] + (files.map { [("detail", $0)] } ?? []) + (isReady ? [("path", file.path)] : [("working", "true")])),
            TextBlock(Self.stampKind, "stamp", [
                ("parent", "pack"), ("class", "h-28"), ("label", "signed by")
            ] + author.stamp(of: owner))
        ]
        blocks.append(TextBlock("box", "end", [("class", "flex-col gap-2 pt-6")]))
        let canPublish = isReady && package != nil && publication != nil
        if canPublish {
            blocks.append(TextBlock("button", "publish", [
                ("parent", "end"), ("title", "Publish to Store"), ("class", "bg-accent"), ("shortcut", "cmd+return"), ("close", "false"), ("wait", "Publishing…")
            ]))
        }
        blocks.append(TextBlock("button", "done", [("parent", "end"), ("title", "Done")] + (canPublish ? [("shortcut", "escape")] : [("class", "bg-accent"), ("shortcut", "cmd+return")])))
        return blocks.map(\.text).joined(separator: "\n")
    }
}
