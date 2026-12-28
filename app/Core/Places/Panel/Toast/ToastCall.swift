import Foundation

enum ToastCall: NounCall {
    case show(ToastNote.Source)
    case remove(String)

    static let noun = CommandNoun("notify", verbs: [
        CommandVerb("--remove", "<id>", rule: CallRule(flags: .needsApp)) { $0.one.map(Self.remove) },
        CommandVerb("", "[--work] [--failure] [--action <name>] [--item <id>] \(Notice.form) <title>...", rule: CallRule(flags: .needsApp)) { words in
            guard let fit = words.fit, let notice = Notice(fit) else { return nil }
            return Self.show(ToastNote.Source(notice: notice, action: fit.value("--action"), item: fit.value("--item"), isWork: fit.has("--work"), isFailure: fit.has("--failure")))
        }
    ])

    func work(in context: CallContext) -> CommandAPI.Work? {
        switch self {
        case .remove(let id):
            return SpotEffect.dropToast(id).work(in: context, name: "notify --remove")
        case .show(var source):
            source.kinds = context.caller?.kinds ?? BlockKind.all
            source.pictures = context.caller?.pictureSites ?? .anySite
            let readsFrame = source.notice.title == nil && source.notice.view == nil
            guard readsFrame || source.notice.sound != nil else { return Self.show(source, in: context) }
            return { [source] in
                var read = source
                if readsFrame { read.notice.view = await context.stdin.text() }
                return await Self.show(read, in: context)()
            }
        }
    }

    private static func show(_ source: ToastNote.Source, in context: CallContext) -> CommandAPI.Work {
        let note: ToastNote
        do {
            var source = source
            source.sound = try source.notice.sound.map { try SoundAsk.read($0, in: context) }
            note = try ToastNote(source)
            if let action = note.action {
                guard let spot = context.caller else { throw SpotError.fault("`--action` of a notification runs an action of its spot, so send the notification from a spot.") }
                _ = try spot.action(action)
            }
        } catch {
            return { CommandAnswer(failure: error, code: 2) }
        }
        return SpotEffect.toast(note).work(in: context, name: "notify")
    }
}
