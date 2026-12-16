import Foundation

public enum PointerTarget: Sendable {
    case panel(CGPoint?)
    case field
    case requests
    case item(SpotItem)
    case floatItem(String, SpotItem)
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
                let slot = id == nil ? pointedSlot(at: point) : nil
                if hub.session.pointedSlot != slot { hub.session.pointedSlot = slot }
                if point != nil { arrangeByKey() }
                guard let index, !menuOwnsPointer, !isArranging || isHubOpen else { return }
                selected = index
            case .field:
                arrangeByKey()
            case .requests:
                guard showsRequests, !menuOwnsPointer, !isArranging else { return }
                selected = Self.requestCard
            case .item(let item):
                guard !menuOwnsPointer else { return }
                openSheet?.list.select(run: item.run)
            case .floatItem(let id, let item):
                guard runs.floating.contains(id) else { return }
                runsByID[id]?.list.select(run: item.run)
            }
        }
    }

    public func hoverItem(_ item: SpotItem?) {
        hoveredItem = item?.run
    }

    var menuOwnsPointer: Bool {
        menu != nil
    }
}
