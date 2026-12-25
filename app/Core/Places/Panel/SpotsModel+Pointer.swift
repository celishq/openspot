import Foundation

public enum PointerTarget: Sendable {
    case panel(CGPoint?)
    case field
    case item(SpotItem?, of: String, moved: Bool)
    case option(SpotItem)
    case menuRow(Int)
}

extension SpotsModel {
    public func point(at target: PointerTarget) {
        asOnePress {
            switch target {
            case .menuRow(let row):
                menu?.point(at: row)
            case .panel(let point):
                let index = point.flatMap { point in placements.first { $0.rect.contains(point) }?.index }
                let id = index.map { visible[$0].id }
                if pointedCard != id { pointedCard = id }
                if hub.session.isPanelPointed != (point != nil) { hub.session.isPanelPointed = point != nil }
                let slot = id == nil ? pointedSlot(at: point) : nil
                if hub.session.pointedSlot != slot { hub.session.pointedSlot = slot }
                if point != nil { arrangeByKey() }
                guard let index, !menuOwnsPointer, !isArranging || isHubOpen else { return }
                selection = .card(index)
            case .field:
                arrangeByKey()
            case .item(let item, let id, let moved):
                let isSheet = openSheetID == id
                guard isSheet || runs.floating.contains(id) else { return }
                if isSheet { hoveredItem = item?.run }
                guard moved, let item, !isSheet || !menuOwnsPointer else { return }
                runsByID[id]?.point(at: item)
            case .option(let item):
                guard !menuOwnsPointer, var draft = form?.draft, draft.choices != nil else { return }
                draft.choose(item.run)
                if draft != form?.draft { form?.draft = draft }
            }
        }
    }

    var menuOwnsPointer: Bool {
        menu != nil
    }
}
