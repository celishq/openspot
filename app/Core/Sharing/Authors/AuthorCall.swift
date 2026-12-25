import Foundation

enum AuthorCall: NounCall {
    case list(String, PrintForm)
    case add(String, String, isConfirmed: Bool)
    case remove(String, String)

    private static let change = CallRule(
        use: .spots, used: "changed the authors of a spot", inShow: .changes("changes who may publish a spot"),
        onlyPerson: "cannot change the authors of a spot. Only you can, with `openspot author` in Terminal."
    )

    static let noun = CommandNoun("author", verbs: [
        CommandVerb("list", "<id | folder> [--json]") { words in
            words.fit.flatMap { fit in fit.rest.count == 1 ? Self.list(fit.rest[0], fit.form) : nil }
        },
        CommandVerb("add", "<id | folder> <handle | account id> [--yes]", rule: change) { words in
            words.fit.flatMap { fit in fit.rest.count == 2 ? Self.add(fit.rest[0], fit.rest[1], isConfirmed: fit.has("--yes")) : nil }
        },
        CommandVerb("remove", "<id | folder> <name | account id>", rule: change) { words in
            words.rest.count == 2 ? Self.remove(words.rest[0], words.rest[1]) : nil
        }
    ])

    var reached: ReachedSpots {
        switch self {
        case .list(let id, _), .add(let id, _, _), .remove(let id, _): .one(id)
        }
    }

    private struct Listed: PrintedRecord {
        let item: String
        let title: String
        let signed: Bool

        var blocks: [[(String, String?)]] {
            [[("item", item), ("title", title), ("signed", String(signed))]]
        }
    }

    func work(in context: CallContext) -> CommandAPI.Work? {
        let (places, app, folder) = (context.places, context.app, context.folder)
        return CommandAnswer.work {
            switch self {
            case .list(let id, let form):
                let authors = try SpotAuthors(of: id, from: folder, in: places)
                return try form.text(of: authors.listed.map { Listed(item: $0.account, title: $0.name, signed: authors.isSigned($0.account)) })
            case .add(let id, let who, let isConfirmed):
                let authors = try SpotAuthors(of: id, from: folder, in: places).editable()
                let author = try await authors.find(who)
                guard isConfirmed else {
                    throw SpotError.failed(1, "\(author.name), account \(author.account), could publish updates of \(authors.title) without you. Run `openspot author add \(id) \(who) --yes` to add them.")
                }
                try authors.add(author)
                await app?.spotsChanged()
                return "Added \(author.name) to the authors of \(authors.title). They can publish once you share or publish its next version.\n"
            case .remove(let id, let who):
                let authors = try SpotAuthors(of: id, from: folder, in: places).editable()
                let name = try authors.remove(who)
                await app?.spotsChanged()
                return "Removed \(name) from the authors of \(authors.title). They can publish until you share or publish its next version.\n"
            }
        }
    }
}
