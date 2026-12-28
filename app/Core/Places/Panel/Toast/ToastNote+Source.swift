import Foundation

extension ToastNote {
    struct Source: Equatable, Sendable {
        static let form = "[--work] [--failure] [--action <name>] [--item <id>] [--detail <words>] [--icon <icon>] [--view <blocks>] [--id <id>] [--timeout <time>] [--sound <sound>] [--title <words>]"

        var title: String?
        var detail: String?
        var icon: String?
        var view: String?
        var id: String?
        var timeout: String?
        var sound: String?
        var action: String?
        var item: String?
        var kinds = BlockKind.all
        var pictures = SiteReach.nowhere
        var isWork = false
        var isFailure = false

        func hiding(_ values: FieldValues) -> Source {
            var hidden = self
            hidden.title = values.hiding(title)
            hidden.detail = values.hiding(detail)
            hidden.view = values.hiding(view)
            return hidden
        }
    }
}

extension ToastNote.Source {
    init?(_ words: CommandForm.Words) {
        guard words.rest.isEmpty || !words.has("--title") else { return nil }
        self.init(
            title: words.value("--title") ?? (words.rest.isEmpty ? nil : words.rest.joined(separator: " ")), detail: words.value("--detail"), icon: words.value("--icon"),
            view: words.value("--view"), id: words.value("--id"), timeout: words.value("--timeout"), sound: words.value("--sound"),
            action: words.value("--action"), item: words.value("--item"), isWork: words.has("--work"), isFailure: words.has("--failure")
        )
    }
}
