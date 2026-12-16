import Foundation

enum ToastCall: NounCall {
    case show(ToastNote.Source, timeout: String?)
    case remove(String)

    static let noun = CommandNoun("notify", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb(
            "", "[--id <id>] [--work] [--action <name>] [--detail <words>] [--icon <icon>] [--view <blocks>] [--timeout <time>] [--title <words>] <title>...",
            rule: CallRule(flags: .needsApp)
        ) { words in
            guard let fit = words.fit, fit.rest.isEmpty || !fit.has("--title") else { return nil }
            return Self.show(ToastNote.Source(
                words: fit.value("--title") ?? (fit.rest.isEmpty ? nil : fit.rest.joined(separator: " ")), detail: fit.value("--detail"), icon: fit.value("--icon"), id: fit.value("--id"),
                action: fit.value("--action"), frame: fit.value("--view"), isWork: fit.has("--work")
            ), timeout: fit.value("--timeout"))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .remove(let id):
            return SpotEffect.dropToast(id).work(in: context, name: "notify --remove")
        case .show(var source, let timeout):
            source.kinds = context.caller?.kinds ?? BlockKind.all
            guard source.words == nil, source.frame == nil else { return Self.show(source, timeout: timeout, in: context) }
            return { [source] in
                var read = source
                read.frame = await context.stdin.text()
                return await Self.show(read, timeout: timeout, in: context)()
            }
        }
    }

    private static func show(_ source: ToastNote.Source, timeout: String?, in context: CallContext) -> CommandAPI.Work {
        let note: ToastNote
        do {
            var source = source
            source.lasts = try Timeout.seconds(timeout)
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
