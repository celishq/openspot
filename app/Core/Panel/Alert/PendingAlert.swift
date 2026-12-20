import Foundation

struct PendingAlert: PrintedRecord {
    struct Button: Encodable {
        let id: String
        let title: String
        let shortcut: String?
    }

    let id: String
    let title: String
    let detail: String?
    let icon: String?
    let from: String?
    let waits: Bool
    let question: Bool
    let notify: Bool
    let due: String
    let left: Int
    let buttons: [Button]
    let view: String?
    let form: String?

    init(_ alert: PanelAlert, at now: Date) {
        id = alert.id.uuidString.lowercased()
        title = alert.title
        detail = alert.detail
        icon = alert.icon?.text
        from = alert.sender
        waits = alert.waits
        question = alert.isQuestion
        notify = alert.notifies
        due = alert.due.formatted(.iso8601)
        left = max(0, Int(alert.due.timeIntervalSince(now).rounded(.up)))
        buttons = alert.buttons.map { Button(id: $0.id, title: $0.title, shortcut: $0.key?.text) }
        view = alert.view
        form = alert.form
    }

    var blocks: [[(String, String?)]] {
        let head: [(String, String?)] = [("item", id), ("title", title), ("detail", detail), ("icon", icon), ("from", from), ("waits", String(waits)), ("question", question ? "true" : nil), ("notify", notify ? "true" : nil), ("due", due), ("left", String(left))]
        let pressed: [(String, String?)] = buttons.flatMap { [("button.\($0.id)", $0.title), ("shortcut.\($0.id)", $0.shortcut)] }
        return [head + pressed + [("view", view), ("form", form)]]
    }
}
