import Foundation

enum ToastCall: NounCall {
    case show(ToastNote.Source)
    case remove(String)

    static let noun = CommandNoun("notify", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb(
            "", "[--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] <title>...",
            rule: CallRule(flags: .needsApp)
        ) { words in
            guard let fit = words.fit else { return nil }
            return Self.show(ToastNote.Source(
                words: fit.rest.isEmpty ? nil : fit.rest.joined(separator: " "), detail: fit.value("--detail"), icon: fit.value("--icon"), id: fit.value("--id"),
                action: fit.value("--action"), isWork: fit.has("--work")
            ))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .remove(let id):
            return SpotEffect.dropToast(id).work(in: context, name: "notify --remove")
        case .show(let source):
            guard source.words == nil else { return Self.show(source, in: context) }
            return {
                var read = source
                read.frame = await context.stdin.text()
                read.kinds = context.caller?.kinds ?? BlockKind.all
                return await Self.show(read, in: context)()
            }
        }
    }

    private static func show(_ source: ToastNote.Source, in context: CallContext) -> CommandAPI.Work {
        let note: ToastNote
        do {
            note = try ToastNote(source)
            if let action = note.action {
                guard let spot = context.caller else { throw SpotError.fault("`--action` of a notification runs an action of its spot, so send the notification from a spot.") }
                _ = try spot.action(action)
            }
        } catch {
            return { CommandAnswer(errors: "\((error as? SpotError)?.reason ?? error.localizedDescription)\n", code: 2) }
        }
        return SpotEffect.toast(note).work(in: context, name: "notify")
    }
}
