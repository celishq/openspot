import Foundation
import Synchronization

public actor AccountSheet {
    public static let id = "openspot/account-sheet"
    public static let stepView = "openspot:share-step"
    static let stepKind = "step"

    public let entry: String
    private let account: Account
    private let draft: AccountDraft
    private let id: String
    private let shortKey: String
    private let since: String?
    private let chop: Chop
    private let resume: @Sendable (AccountKey?) async -> Void
    private let signedHandle: @Sendable (AccountKey) async -> String?
    private var handle: String
    private var problem: String?
    private let ownKeyPage = Mutex(false)
    private var phrase = ""
    private var ownHandle = ""

    init(entry: String, account: Account, draft: AccountDraft, key: AccountKey, chop: Chop = .plain, handle: String, resume: @escaping @Sendable (AccountKey?) async -> Void, signedHandle: @escaping @Sendable (AccountKey) async -> String?) {
        self.entry = entry
        self.account = account
        self.draft = draft
        id = key.account ?? ""
        shortKey = AccountKey.short(key.npub)
        since = AccountStatus.sinceLine(of: AccountRecord.day(of: Date()))
        self.chop = chop
        self.handle = handle
        self.resume = resume
        self.signedHandle = signedHandle
    }

    public nonisolated var asksOwnKey: Bool {
        ownKeyPage.withLock { $0 }
    }

    func forgetWords() {
        phrase = ""
        problem = nil
    }

    public nonisolated var spot: Spot {
        Spot(
            id: Self.id, name: "Account", url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "person.crop.circle", triggers: .sheet,
            isFound: false, order: .max, host: .accountSheet(self), isOnPanel: false, views: [Self.stepKind: Self.stepView, SharedSpot.stampKind: SharedSpot.stampView]
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        let fields = TextBlock.blocks(in: input ?? "").first
        switch arguments.first ?? "" {
        case "show", "claim", "sign", "stamp", "key", "found":
            break
        case "handle":
            handle = await draft.type(fields?.value("input.openspot.value") ?? "")
            problem = nil
        case "own-handle":
            ownHandle = AccountHandle.suggestion(from: fields?.value("input.openspot.value") ?? "")
            problem = nil
        case "create":
            if let typed = fields?.value("input.handle") { handle = await draft.type(typed) }
            if await draft.create() {
                problem = nil
                await resume(nil)
            } else {
                problem = await draft.failure
            }
        case "own", "new":
            let isOwn = arguments.first == "own"
            ownKeyPage.withLock { $0 = isOwn }
            problem = nil
        case "phrase":
            phrase = fields?.value("input.openspot.value") ?? ""
            problem = nil
            await fillHandle()
        case "sign-in":
            phrase = fields?.value("input.phrase") ?? phrase
            ownHandle = AccountHandle.suggestion(from: fields?.value("input.own-handle") ?? ownHandle)
            do {
                let signedIn = try await account.signIn(AccountPhrase(phrase), handle: ownHandle.isEmpty ? nil : ownHandle, to: "sign in and sign your spot")
                problem = nil
                phrase = ""
                await resume(signedIn)
            } catch let error as SpotError {
                problem = error.reason
            }
        default:
            throw SpotError.failed(1, "This sheet cannot do that.")
        }
        return HostAnswer(frame: asksOwnKey ? ownFrame : frame)
    }

    private func fillHandle() async {
        let typed = AccountPhrase(phrase)
        guard ownHandle.isEmpty, typed.canSignIn, let key = try? typed.key(), let signed = await signedHandle(key) else { return }
        ownHandle = signed
    }

    private func head(_ title: String, _ lead: String) -> [TextBlock] {
        [
            RootKey.block([.init(key: "class", value: "gap-0")]),
            TextBlock("box", "head", [("class", "gap-2 px-1.5 pt-3")]),
            TextBlock("text", "heading", [("parent", "head"), ("class", "font-heading"), ("value", title)]),
            TextBlock("text", "lead", [("parent", "head"), ("class", "font-subheading text-secondary"), ("value", lead)]),
            TextBlock("box", "steps", [("class", "gap-inner pt-5")])
        ]
    }

    private var problemBlocks: [TextBlock] {
        problem.map {
            [
                TextBlock("box", "problem", [("parent", "steps"), ("class", "flex-row items-center gap-2")]),
                TextBlock("picture", "problem-icon", [("parent", "problem"), ("class", "size-4 shrink-0 text-bad"), ("value", "exclamationmark.triangle")]),
                TextBlock("text", "problem-words", [("parent", "problem"), ("class", "grow"), ("value", $0), ("color", "bad")])
            ]
        } ?? []
    }

    private var frame: String {
        let blocks = head("Publish as yourself", "Your handle names you on every spot you share. No email, no password.") + [
            TextBlock("box", "claim-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("claim", in: "claim-step", icon: "at", "Your handle", "Openspot claims it when you share.", lines: 1),
            TextBlock("field", "handle", [("parent", "claim-step"), ("placeholder", "yourname"), ("value", handle)]),
            TextBlock("box", "sign-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("sign", in: "sign-step", icon: "checkmark.seal", "Your stamp", "It shows that the spot comes from you.", lines: 1),
            TextBlock(SharedSpot.stampKind, "stamp", [
                ("parent", "sign-step"), ("class", "h-24"), ("preview", "true")
            ] + Author(account: id, handle: handle.isEmpty ? "yourname" : handle, chop: chop, shortKey: shortKey, since: since).stamp)
        ] + problemBlocks + [
            TextBlock("box", "end", [("class", "gap-inner pt-6")]),
            TextBlock("button", "create", [("parent", "end"), ("title", "Create Account and Share"), ("shortcut", "cmd+return"), ("class", "bg-accent"), ("close", "false")]),
            TextBlock("button", "own", [("parent", "end"), ("title", "I Already Have an Account"), ("close", "false")])
        ]
        return blocks.map(\.text).joined(separator: "\n")
    }

    private var ownFrame: String {
        let found: [TextBlock] = AccountPhrase(phrase).remark(isSignedIn: false).map { remark in
            let words = [remark.text, remark.detail].compactMap { $0 }.joined(separator: " ")
            let tone = remark.tone == .quiet ? [] : [("color", remark.tone.rawValue)]
            let icon = remark.symbol.map { [TextBlock("picture", "found-icon", [("parent", "found"), ("class", "size-4 shrink-0 text-secondary"), ("value", $0)])] } ?? []
            return [TextBlock("box", "found", [("parent", "key-step"), ("class", "flex-row items-center gap-2")])] + icon + [TextBlock("text", "found-words", [("parent", "found"), ("class", "grow"), ("value", words)] + tone)]
        } ?? []
        let blocks = head("Sign in", "Type the 12 recovery words of your account.") + [
            TextBlock("box", "key-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("key", in: "key-step", icon: "list.number", "Your recovery words", "They stay on this Mac.", lines: 1),
            TextBlock("field", "phrase", [("parent", "key-step"), ("class", "h-24"), ("variant", "multiline"), ("placeholder", "word1 word2 word3 …"), ("value", phrase)])
        ] + found + [
            TextBlock("box", "claim-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("claim", in: "claim-step", icon: "at", "Your handle", "Openspot fills it in when it knows your account.", lines: 1),
            TextBlock("field", "own-handle", [("parent", "claim-step"), ("placeholder", "yourname"), ("value", ownHandle)])
        ] + problemBlocks + [
            TextBlock("box", "end", [("class", "gap-inner pt-6")]),
            TextBlock("button", "sign-in", [("parent", "end"), ("title", "Sign In and Share"), ("shortcut", "cmd+return"), ("class", "bg-accent"), ("close", "false")]),
            TextBlock("button", "new", [("parent", "end"), ("title", "Create a New Account"), ("close", "false")])
        ]
        return blocks.map(\.text).joined(separator: "\n")
    }

    private static func step(_ id: String, in box: String, icon: String, _ title: String, _ detail: String, lines: Int) -> TextBlock {
        TextBlock(stepKind, id, [("parent", box), ("class", lines == 1 ? "h-10" : "h-12"), ("title", title), ("detail", detail), ("icon", icon)])
    }
}

extension AccountSheet: Equatable {
    public static func == (left: AccountSheet, right: AccountSheet) -> Bool {
        left === right
    }
}
