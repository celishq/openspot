import Foundation

public struct Tile: Identifiable, Equatable, Sendable {
    private static let offPanel = "Off panel"

    public let id: String
    public let kind: HubListItem.Kind
    public let title: String
    public let line: String
    public let note: String?
    public let mark: HubMark?
    public let isOffPanel: Bool
    public let size: SpotSize?
    public let card: SampleCard?
    public let level: SpotLevel?

    init(_ item: HubListItem, card: SampleCard?) {
        id = item.id
        kind = item.kind
        title = item.title
        line = item.line
        note = item.note
        mark = item.mark
        isOffPanel = item.isYours && item.panel == .off
        size = item.cardSize(with: card)
        self.card = card
        if case .store(let spot) = item.kind, case let level = SpotReach(spot: spot).level, level.isMarked { self.level = level } else { level = nil }
    }

    public var caption: String? {
        kind.isStore && !line.isEmpty ? line : nil
    }

    public var hasFoot: Bool {
        kind.isStore
    }

    public var spoken: String {
        ([line, mark?.title ?? "", level?.title ?? ""] + (isOffPanel ? [Self.offPanel] : [])).filter { !$0.isEmpty }.joined(separator: ", ")
    }

    public var hint: String? {
        let words = switch mark {
        case .needsYou, .update, .changed, .running, .off: [mark?.title]
        case .installed: [mark?.title, note]
        case .get, nil: [note]
        }
        let told = kind.isStore ? [] : [line.isEmpty ? nil : line]
        let lines = (told + [level?.title] + words + [isOffPanel ? Self.offPanel : nil]).compactMap(\.self)
        return lines.isEmpty ? nil : lines.joined(separator: "\n")
    }

    public var spot: Spot? {
        kind.spot
    }
}
