import Foundation

struct SenderRecord: PrintedRecord, Equatable {
    let name: String
    let made: String?
    let used: String?
    let notify: Bool

    init?(_ block: TextBlock) {
        guard let first = block.fields.first, first.key == "item", !first.value.isEmpty else { return nil }
        name = first.value
        made = block.value("made")
        used = block.value("used")
        notify = block.value("notify") != "false"
    }

    var blocks: [[(String, String?)]] {
        [[("item", name), ("made", made), ("used", used), ("notify", String(notify))]]
    }
}
