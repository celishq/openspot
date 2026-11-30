import Foundation

public actor ShareSetup {
    public static let id = "openspot/share-setup"
    public static let stepView = "openspot:share-step"
    static let stepKind = "step"

    public let entry: String
    private let account: Account
    private let key: AccountKey
    private let chop: Chop
    private let resume: @Sendable () async -> Void
    private let ownKey: @Sendable () async -> Void
    private var handle: String
    private var problem: String?

    init(entry: String, account: Account, key: AccountKey, chop: Chop = .plain, handle: String, resume: @escaping @Sendable () async -> Void, ownKey: @escaping @Sendable () async -> Void) {
        self.entry = entry
        self.account = account
        self.key = key
        self.chop = chop
        self.handle = handle
        self.resume = resume
        self.ownKey = ownKey
    }

    public nonisolated var spot: Spot {
        Spot(
            id: Self.id, name: "Account", url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "person.crop.circle", triggers: .sheet,
            isFound: false, order: .max, host: .shareSetup(self), isOnGrid: false, views: [Self.stepKind: Self.stepView, SharedSpot.stampKind: SharedSpot.stampView]
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        let fields = TextBlock.blocks(in: input ?? "").first
        switch arguments.first ?? "" {
        case "show", "claim", "sign", "stamp":
            break
        case "handle":
            handle = AccountHandle.suggestion(from: fields?.value("input.value") ?? "")
            problem = nil
        case "create":
            handle = AccountHandle.suggestion(from: fields?.value("input.handle") ?? handle)
            guard AccountHandle(handle) != nil else {
                problem = AccountHandle.rule
                break
            }
            problem = nil
            try account.keep(key, handle: handle)
            await resume()
        case "own":
            await ownKey()
        default:
            throw SpotError.failed(1, "This sheet cannot do that.")
        }
        return HostAnswer(frame: frame)
    }

    private var frame: String {
        var blocks = [
            RootKey.block([.init(key: "class", value: "gap-0")]),
            Self.block("box", "head", [("class", "gap-2 px-1.5 pt-3")]),
            Self.block("text", "heading", [("parent", "head"), ("class", "font-heading"), ("title", "Create your account")]),
            Self.block("text", "lead", [("parent", "head"), ("class", "font-lead text-secondary"), ("title", "No email and no password. Your key is your account.")]),
            Self.block("box", "steps", [("class", "gap-part pt-5")]),
            Self.block("box", "claim-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("claim", in: "claim-step", icon: "at", "Your handle", "Your name on your spots.", lines: 1),
            Self.block("field", "handle", [("parent", "claim-step"), ("grow", "false"), ("placeholder", "yourname"), ("value", handle)]),
            Self.block("box", "sign-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("sign", in: "sign-step", icon: "key", "Your key and its stamp", "It signs each spot you share. Back it up in Settings › Account.", lines: 2),
            Self.block(SharedSpot.stampKind, "stamp", [
                ("parent", "sign-step"), ("class", "h-24"), ("grow", "false"), ("preview", "true"), ("title", "@\(handle.isEmpty ? "yourname" : handle)"),
                ("detail", AccountKey.short(key.npub)), ("npub", key.npub)
            ] + chop.fields)
        ]
        if let problem { blocks.append(Self.block("text", "problem", [("parent", "steps"), ("title", problem), ("icon", "exclamationmark.triangle"), ("tone", "bad")])) }
        blocks += [
            Self.block("box", "end", [("class", "gap-part pt-6")]),
            Self.block("button", "create", [("parent", "end"), ("title", "Create Account and Share"), ("shortcut", "cmd+return"), ("class", "bg-accent"), ("close", "false")]),
            Self.block("button", "own", [("parent", "end"), ("title", "I Already Have a Key")])
        ]
        return blocks.map(\.text).joined(separator: "\n")
    }

    private static func step(_ id: String, in box: String, icon: String, _ title: String, _ detail: String, lines: Int) -> TextBlock {
        block(stepKind, id, [("parent", box), ("class", lines == 1 ? "h-10" : "h-12"), ("grow", "false"), ("title", title), ("detail", detail), ("icon", icon)])
    }

    static func block(_ kind: String, _ id: String, _ fields: [(String, String)]) -> TextBlock {
        TextBlock(fields: [.init(key: kind, value: id)] + fields.map { .init(key: $0.0, value: $0.1) })
    }
}

extension ShareSetup: Equatable {
    public static func == (left: ShareSetup, right: ShareSetup) -> Bool {
        left === right
    }
}
