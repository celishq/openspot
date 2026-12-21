import Foundation

public final class SetupReview: Equatable, Sendable {
    public static let id = "openspot/setup-review"

    let setup: IncomingSetup
    private let added: @Sendable () async -> Void

    init(setup: IncomingSetup, added: @escaping @Sendable () async -> Void) {
        self.setup = setup
        self.added = added
    }

    public static func == (one: SetupReview, other: SetupReview) -> Bool {
        one === other
    }

    public var spot: Spot {
        Spot(
            id: Self.id, name: "Setup", url: URL(fileURLWithPath: NSTemporaryDirectory()), kind: .list, symbol: "square.on.square", triggers: .sheet,
            isFound: false, order: .max, host: .setup(self), isOnPanel: false
        ).builtIn()
    }

    func answer(_ arguments: [String], input: String?) async throws -> HostAnswer {
        switch arguments.first {
        case "add":
            let typed = TextBlock.blocks(in: input ?? "").first?.value("input.clash")
            do {
                let said = try await setup.add(setup.clashes.isEmpty ? nil : typed.flatMap(SpotClash.init(rawValue:)) ?? .keepBoth)
                await added()
                let lines = said.split(separator: "\n").map(String.init)
                let first = lines[0].components(separatedBy: ". To switch").first ?? lines[0]
                return HostAnswer(frame: frame, effects: [.toast(ToastNote(words: ([first + ". Switch to it in Setups."] + lines.dropFirst()).joined(separator: "\n")))])
            } catch {
                return HostAnswer(frame: frame, effects: [.toast(.failure("Openspot didn't add the setup. \(SpotsModel.reason(error))"))])
            }
        case "show", "clash": return HostAnswer(frame: frame)
        default: throw SpotError.failed(1, "This sheet cannot do that.")
        }
    }

    var frame: String {
        let config = setup.file.config
        let count = setup.items.count
        let facts = [count == 1 ? "1 spot" : "\(count) spots", config.theme.map { "\($0) theme" }, "\(config.panel.columns) columns"].compactMap { $0 }
        var blocks = [
            RootKey.block([.init(key: "class", value: "gap-section")]),
            TextBlock("box", "head", [("class", "gap-1 px-1.5 pt-3")]),
            TextBlock("text", "heading", [("parent", "head"), ("class", "font-heading"), ("value", setup.file.name)]),
            TextBlock("text", "lead", [("parent", "head"), ("class", "font-subheading text-secondary"), ("value", facts.joined(separator: " · "))])
        ]
        blocks += preview + setup.items.flatMap(rows)
        if !setup.clashes.isEmpty {
            blocks += [
                TextBlock("field", "clash", [("type", "choice"), ("title", "Another spot has the same name"), ("value", SpotClash.keepBoth.rawValue)]),
                TextBlock("option", SpotClash.keepBoth.rawValue, [("parent", "clash"), ("title", "Keep Both")]),
                TextBlock("option", SpotClash.replace.rawValue, [("parent", "clash"), ("title", "Replace Mine")])
            ]
        }
        let left = setup.refused.map(\.name)
        let title = left.isEmpty ? "Add Setup" : "Add Setup Without \(ListFormatter.localizedString(byJoining: left))"
        blocks.append(TextBlock("button", "add", [("title", title), ("class", "bg-accent"), ("shortcut", "cmd+return"), ("wait", "Adding…")]))
        return blocks.map(\.text).joined(separator: "\n")
    }

    private func rows(_ item: IncomingSetup.Item) -> [TextBlock] {
        let row = "spot-\(item.id)"
        let isRefused = !item.isNew && item.origin != .yours
        var blocks = [
            TextBlock("box", row, [("class", "bg-tile rounded-card p-3 flex-row gap-3")]),
            TextBlock("picture", "\(row)-icon", [("parent", row), ("class", "size-4 shrink-0" + (isRefused ? " text-bad" : "")), ("value", item.symbol)]),
            TextBlock("box", "\(row)-words", [("parent", row), ("class", "grow gap-1")]),
            TextBlock("text", "\(row)-name", [("parent", "\(row)-words"), ("value", item.name)]),
            TextBlock("text", "\(row)-from", [("parent", "\(row)-words"), ("class", "text-secondary"), ("value", IncomingSetup.words(of: item) + (item.isClash ? ". You have another spot of this name" : ""))])
        ]
        guard item.isNew, let review = item.review else { return blocks }
        let can = SpotCanDo.Row.allCases.compactMap { kind -> String? in
            let words = review.canDo.facts.filter { $0.row == kind }.map(\.words)
            return words.isEmpty ? nil : "\(kind.rawValue): \(words.joined(separator: ", "))"
        }
        for (index, line) in can.enumerated() {
            blocks.append(TextBlock("text", "\(row)-can-\(index)", [("parent", "\(row)-words"), ("class", "text-secondary"), ("value", line)]))
        }
        return blocks
    }

    private var preview: [TextBlock] {
        let config = setup.file.config
        let defaults = setup.places.readDefaultConfig().arrangement
        let own = Dictionary(setup.items.flatMap(\.spots).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let mine = Dictionary(((try? setup.places.spots.scan())?.spots ?? []).map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let ids = config.arrangement.choices.map(\.id) + defaults.choices.map(\.id).filter { !config.arrangement.names($0) }
        let shown = ids.filter { id in
            (config.arrangement.isOnPanel(of: id) ?? defaults.isOnPanel(of: id)) == true && config.setting(ReservedSetting.enabled, of: id) != "false"
        }.compactMap { id in own[id] ?? mine[id] }
        let panel = config.panel
        let laid = panel.place(shown.map { spot in
            PanelSpot(size: config.arrangement.size(of: spot.id) ?? spot.size, cell: config.arrangement.cells(of: spot.id)?[panel.columns])
        })
        guard !laid.isEmpty else { return [] }
        var blocks = [TextBlock("box", "panel", [("class", "bg-inset rounded-card p-3 grid grid-cols-\(panel.columns) gap-1")])]
        var taken = Set<PanelCell>()
        for place in laid.sorted(by: { ($0.row, $0.column) < ($1.row, $1.column) }) {
            for row in place.row..<(place.row + place.size.rows) {
                for column in place.column..<(place.column + place.size.columns) { taken.insert(PanelCell(row: row, column: column)) }
            }
        }
        let last = taken.map(\.row).max() ?? 0
        for row in 0...last {
            for column in 0..<panel.columns {
                if let place = laid.first(where: { $0.row == row && $0.column == column }) {
                    let id = "cell-\(row)-\(column)"
                    blocks.append(TextBlock("box", id, [("parent", "panel"), ("class", "bg-tile rounded h-\(place.size.rows * 10) items-center justify-center col-span-\(place.size.columns) row-span-\(place.size.rows)")]))
                    blocks.append(TextBlock("picture", "\(id)-icon", [("parent", id), ("class", "size-4"), ("value", shown[place.index].symbol)]))
                } else if !taken.contains(PanelCell(row: row, column: column)) {
                    blocks.append(TextBlock("box", "free-\(row)-\(column)", [("parent", "panel"), ("class", "h-10")]))
                }
            }
        }
        return blocks
    }
}
