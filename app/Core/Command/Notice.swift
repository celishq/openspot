import Foundation

struct Notice: Equatable, Sendable {
    static let form = "[--detail <words>] [--icon <icon>] [--view <blocks>] [--id <id>] [--timeout <time>] [--sound <sound>] [--title <words>]"

    var title: String?
    var detail: String?
    var icon: String?
    var view: String?
    var id: String?
    var timeout: String?
    var sound: String?

    func lasts() throws -> TimeInterval? {
        try Timeout.seconds(timeout)
    }

    func hiding(_ values: FieldValues) -> Notice {
        var hidden = self
        hidden.title = values.hiding(title)
        hidden.detail = values.hiding(detail)
        hidden.view = values.hiding(view)
        return hidden
    }
}

extension Notice {
    init?(_ words: CommandForm.Words) {
        guard words.rest.isEmpty || !words.has("--title") else { return nil }
        self.init(
            title: words.value("--title") ?? (words.rest.isEmpty ? nil : words.rest.joined(separator: " ")), detail: words.value("--detail"), icon: words.value("--icon"),
            view: words.value("--view"), id: words.value("--id"), timeout: words.value("--timeout"), sound: words.value("--sound")
        )
    }
}
