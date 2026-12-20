import Foundation

extension PanelAlert {
    struct Source: Equatable, Sendable {
        private static let buttonKeys = ["title", "icon", ViewNode.classKey, ViewNode.parentKey]
        private static let viewKinds = [BlockKind.text, .number, .picture, .box, .button].map(\.word)
        private static let formKinds = [BlockKind.field.word]

        var notice: Notice
        var approve: String?
        var reject: String?
        var form: String?
        var sender: String?
        var spot: Spot?
        var remote: String?
        var notifies = false
        var due: Date?

        var key: Key? {
            notice.id.map { Key(spot: spot?.id, id: $0) }
        }

        var icon: Icon? {
            let icon = Icon(text: notice.icon)
            return spot.flatMap { icon?.placed(beside: $0.url) } ?? icon
        }

        func hiding(_ values: FieldValues) -> Source {
            var hidden = self
            hidden.notice = notice.hiding(values)
            hidden.approve = values.hiding(approve)
            hidden.reject = values.hiding(reject)
            hidden.form = values.hiding(form)
            return hidden
        }

        func blocks() throws -> (view: [TextBlock]?, buttons: [TextBlock], fields: [TextBlock]) {
            let view = try notice.view.map { try Self.blocks(in: $0, of: "--view", kinds: Self.viewKinds) }
            let fields = try form.map { try Self.blocks(in: $0, of: "--form", kinds: Self.formKinds) } ?? []
            if view != nil, approve != nil || reject != nil {
                throw SpotError.fault("A `--view` holds its own buttons, such as a `button=approve` block, so leave out `--approve` and `--reject`.")
            }
            if approve == nil, reject != nil { throw SpotError.fault("An alert with `--reject` needs `--approve` too.") }
            let buttons = view?.filter { $0.fields.first?.key == PanelAlert.buttonWord } ?? [("reject", reject), ("approve", approve)].compactMap { id, title in
                title.map { TextBlock(PanelAlert.buttonWord, id, [("title", $0)]) }
            }
            try Self.check((view ?? buttons) + fields, buttons: buttons, fields: fields)
            return (view, buttons, fields)
        }

        private static func blocks(in text: String, of flag: String, kinds: [String]) throws -> [TextBlock] {
            let blocks = Frame.grouping(TextBlock.blocks(in: text))
            guard !blocks.isEmpty else { throw SpotError.fault("`\(flag)` holds no block.") }
            if let other = blocks.first(where: { !kinds.contains($0.fields.first?.key ?? "") || BlockKind.items.holds($0) || BlockKind.peek.holds($0) }) {
                throw SpotError.fault("`\(flag)` can't hold the block `\(other.firstLine)`. It takes \(kinds.map { "`\($0)`" }.joined(separator: ", ")).")
            }
            return blocks
        }

        private static func check(_ blocks: [TextBlock], buttons: [TextBlock], fields: [TextBlock]) throws {
            guard buttons.count <= PanelAlert.buttonLimit else { throw SpotError.fault("An alert takes up to \(PanelAlert.buttonLimit) buttons.") }
            if buttons.isEmpty, !fields.isEmpty { throw SpotError.fault("An alert with a `--form` needs `--approve`, or a button in its `--view`, which sends the answer.") }
            for button in buttons {
                if let key = button.fields.dropFirst().first(where: { !buttonKeys.contains($0.key) })?.key {
                    throw SpotError.fault("The button \(PanelAlert.name(of: button)) of an alert has no key `\(key)`. It takes \(buttonKeys.map { "`\($0)`" }.joined(separator: ", ")).")
                }
            }
            var names: Set<String> = []
            for name in blocks.map(PanelAlert.name) where !names.insert(name).inserted {
                throw SpotError.fault("An alert names `\(name)` twice. Give each block its own name.")
            }
            for field in fields {
                let name = PanelAlert.name(of: field)
                guard name != PanelAlert.buttonWord else { throw SpotError.fault("A field of an alert can't be named `\(PanelAlert.buttonWord)`, which names the pressed button.") }
                if PanelAlert.isChoice(field), field.children.isEmpty { throw SpotError.fault("The field \(name) of an alert needs options.") }
            }
            if let name = names.first(where: { $0.isEmpty || $0.hasPrefix(PanelAlert.ownPrefix) }) {
                throw SpotError.fault("An alert can't name a block `\(name)`.")
            }
        }
    }
}
