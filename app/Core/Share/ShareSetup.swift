import Foundation
import Synchronization

public actor ShareSetup {
    public static let id = "openspot/share-setup"
    public static let stepView = "openspot:share-step"
    static let stepKind = "step"

    public let entry: String
    private let account: Account
    private let key: AccountKey
    private let id: String
    private let chop: Chop
    private let resume: @Sendable (AccountKey?) async -> Void
    private let signedHandle: @Sendable (AccountKey) async -> String?
    private var handle: String
    private var problem: String?
    private let ownKeyPage = Mutex(false)
    private var phrase = ""
    private var ownHandle = ""

    init(entry: String, account: Account, key: AccountKey, chop: Chop = .plain, handle: String, resume: @escaping @Sendable (AccountKey?) async -> Void, signedHandle: @escaping @Sendable (AccountKey) async -> String?) {
        self.entry = entry
        self.account = account
        self.key = key
        id = key.account ?? ""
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
            isFound: false, order: .max, host: .shareSetup(self), isOnGrid: false, views: [Self.stepKind: Self.stepView, SharedSpot.stampKind: SharedSpot.stampView]
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        let fields = TextBlock.blocks(in: input ?? "").first
        switch arguments.first ?? "" {
        case "show", "claim", "sign", "stamp", "key", "found":
            break
        case "handle":
            handle = AccountHandle.suggestion(from: fields?.value("input.value") ?? "")
            problem = nil
        case "own-handle":
            ownHandle = AccountHandle.suggestion(from: fields?.value("input.value") ?? "")
            problem = nil
        case "create":
            handle = AccountHandle.suggestion(from: fields?.value("input.handle") ?? handle)
            guard AccountHandle(handle) != nil else {
                problem = AccountHandle.rule
                break
            }
            do {
                try await account.keep(key, handle: handle)
                problem = nil
                await resume(nil)
            } catch let error as SpotError {
                problem = error.reason
            }
        case "own", "new":
            let isOwn = arguments.first == "own"
            ownKeyPage.withLock { $0 = isOwn }
            problem = nil
        case "phrase":
            phrase = fields?.value("input.value") ?? ""
            problem = nil
            await fillHandle()
        case "sign-in":
            phrase = fields?.value("input.phrase") ?? phrase
            ownHandle = AccountHandle.suggestion(from: fields?.value("input.own-handle") ?? ownHandle)
            guard (try? AccountPhrase(phrase).key())?.words != nil || !AccountPhrase(phrase).canSignIn else {
                problem = AccountPhrase.nsecNote
                break
            }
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
            TextBlock("text", "heading", [("parent", "head"), ("class", "font-heading"), ("title", title)]),
            TextBlock("text", "lead", [("parent", "head"), ("class", "font-lead text-secondary"), ("title", lead)]),
            TextBlock("box", "steps", [("class", "gap-part pt-5")])
        ]
    }

    private var problemBlocks: [TextBlock] {
        problem.map { [TextBlock("text", "problem", [("parent", "steps"), ("title", $0), ("icon", "exclamationmark.triangle"), ("tone", "bad")])] } ?? []
    }

    private var frame: String {
        let blocks = head("Create your account", "No email and no password. Your key is your account.") + [
            TextBlock("box", "claim-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("claim", in: "claim-step", icon: "at", "Your handle", "Your name on your spots.", lines: 1),
            TextBlock("field", "handle", [("parent", "claim-step"), ("grow", "false"), ("placeholder", "yourname"), ("value", handle)]),
            TextBlock("box", "sign-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("sign", in: "sign-step", icon: "key", "Your key and its stamp", "It signs each spot you share. Back it up in Settings › Account.", lines: 2),
            TextBlock(SharedSpot.stampKind, "stamp", [
                ("parent", "sign-step"), ("class", "h-24"), ("grow", "false"), ("preview", "true")
            ] + Author(account: id, handle: handle.isEmpty ? "yourname" : handle, chop: chop).stamp)
        ] + problemBlocks + [
            TextBlock("box", "end", [("class", "gap-part pt-6")]),
            TextBlock("button", "create", [("parent", "end"), ("title", "Create Account and Share"), ("shortcut", "cmd+return"), ("class", "bg-accent"), ("close", "false")]),
            TextBlock("button", "own", [("parent", "end"), ("title", "I Already Have a Key"), ("close", "false")])
        ]
        return blocks.map(\.text).joined(separator: "\n")
    }

    private var ownFrame: String {
        let line = AccountPhrase(phrase).line(isSignedIn: false)
        let found: [TextBlock] = line["title"].map { title in
            let words = [title, line["detail"]].compactMap { $0 }.joined(separator: " ")
            return [TextBlock("text", "found", [("parent", "key-step"), ("title", words)] + ["icon", "tone"].compactMap { key in line[key].map { (key, $0) } })]
        } ?? []
        let blocks = head("Use your own key", "Your 12 words, or an nsec. The key stays on this Mac.") + [
            TextBlock("box", "key-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("key", in: "key-step", icon: "key", "Your key", "It signs each spot you share.", lines: 1),
            TextBlock("field", "phrase", [("parent", "key-step"), ("class", "h-24"), ("grow", "false"), ("type", "multiline"), ("placeholder", "12 words, or nsec1…"), ("value", phrase)])
        ] + found + [
            TextBlock("box", "claim-step", [("parent", "steps"), ("class", "bg-tile rounded-card p-3 gap-4")]),
            Self.step("claim", in: "claim-step", icon: "at", "Your handle", "Your name on your spots.", lines: 1),
            TextBlock("field", "own-handle", [("parent", "claim-step"), ("grow", "false"), ("placeholder", "yourname"), ("value", ownHandle)])
        ] + problemBlocks + [
            TextBlock("box", "end", [("class", "gap-part pt-6")]),
            TextBlock("button", "sign-in", [("parent", "end"), ("title", "Sign In and Share"), ("shortcut", "cmd+return"), ("class", "bg-accent"), ("close", "false")]),
            TextBlock("button", "new", [("parent", "end"), ("title", "Create a New Key"), ("close", "false")])
        ]
        return blocks.map(\.text).joined(separator: "\n")
    }

    private static func step(_ id: String, in box: String, icon: String, _ title: String, _ detail: String, lines: Int) -> TextBlock {
        TextBlock(stepKind, id, [("parent", box), ("class", lines == 1 ? "h-10" : "h-12"), ("grow", "false"), ("title", title), ("detail", detail), ("icon", icon)])
    }
}

extension ShareSetup: Equatable {
    public static func == (left: ShareSetup, right: ShareSetup) -> Bool {
        left === right
    }
}
