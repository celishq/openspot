import Foundation

public struct ActionMenuFrame: Equatable, Sendable {
    public enum Edge: Equatable, Sendable { case top, bottom }
    public enum Side: Equatable, Sendable { case left, right }

    private static let leftTie: CGFloat = 1

    public let rect: CGRect
    public let stillEdge: Edge
    public let side: Side

    public init(item: CGRect, menu: ActionMenu, bounds: CGRect) {
        self.init(item: item, height: menu.fullHeight, bounds: bounds)
    }

    public init(item: CGRect, height: CGFloat, bounds: CGRect) {
        let width = SpotTokens.menuWidth
        let isOnLeft = item.midX <= bounds.midX + Self.leftTie
        var origin: CGPoint
        if item.width <= SpotTokens.cell {
            origin = CGPoint(x: isOnLeft ? item.maxX + SpotTokens.placeGap : item.minX - SpotTokens.placeGap - width, y: item.minY)
        } else {
            let under = item.maxY + SpotTokens.placeGap
            let over = item.minY - SpotTokens.placeGap - height
            let y = under + height <= bounds.maxY || over < bounds.minY ? under : over
            origin = CGPoint(x: isOnLeft ? item.minX : item.maxX - width, y: y)
        }
        origin.x = min(max(origin.x, bounds.minX), bounds.maxX - width)
        origin.y = max(min(origin.y, bounds.maxY - height), bounds.minY)
        rect = CGRect(origin: origin, size: CGSize(width: width, height: height))
        stillEdge = origin.y + height / 2 < item.midY ? .bottom : .top
        side = isOnLeft ? .left : .right
    }

    public init(row: CGRect, pointer: CGPoint, height: CGFloat, bounds: CGRect) {
        let width = SpotTokens.menuWidth
        let under = row.maxY + SpotTokens.placeGap
        let over = row.minY - SpotTokens.placeGap - height
        let isUnder = under + height <= bounds.maxY
        let isBeside = !isUnder && over < bounds.minY
        let isOnLeft = (isBeside ? row.maxX + SpotTokens.placeGap : pointer.x) + width <= bounds.maxX
        let x = isBeside ? (isOnLeft ? row.maxX + SpotTokens.placeGap : row.minX - SpotTokens.placeGap - width) : isOnLeft ? pointer.x : pointer.x - width
        let y = isBeside ? pointer.y : isUnder ? under : over
        rect = CGRect(x: min(max(x, bounds.minX), bounds.maxX - width), y: max(min(y, bounds.maxY - height), bounds.minY), width: width, height: height)
        stillEdge = isUnder || isBeside ? .top : .bottom
        side = isOnLeft ? .left : .right
    }

    public static func bounds(under top: CGFloat, in panel: CGRect = SpotTokens.windowFrame) -> CGRect {
        let bottom = SpotTokens.windowHeight - SpotTokens.halo - SpotTokens.hintBlock
        return CGRect(x: panel.minX + SpotTokens.menuMargin, y: top, width: panel.width - 2 * SpotTokens.menuMargin, height: bottom - top)
    }

    public func submenuRect(beside row: CGRect, rows: Int, in bounds: CGRect) -> CGRect {
        let size = CGSize(width: SpotTokens.menuWidth, height: SpotTokens.menuHeight(rows: rows))
        let right = rect.maxX + SpotTokens.submenuGap
        let left = rect.minX - SpotTokens.submenuGap - size.width
        let x = right + size.width <= bounds.maxX || left < bounds.minX ? right : left
        let y = max(min(row.minY - SpotTokens.menuPadding, bounds.maxY - size.height), bounds.minY)
        return CGRect(origin: CGPoint(x: x, y: y), size: size)
    }

    public func rect(height: CGFloat) -> CGRect {
        CGRect(x: rect.minX, y: stillEdge == .bottom ? rect.maxY - height : rect.minY, width: rect.width, height: height)
    }

    public func rect(of menu: ActionMenu) -> CGRect {
        rect(height: menu.height)
    }

    public func lines(of menu: ActionMenu) -> [PlacedLine] {
        let menuRect = rect(of: menu)
        let x = menuRect.minX + SpotTokens.menuPadding
        let width = menuRect.width - 2 * SpotTokens.menuPadding
        var lines = menu.lines
        if stillEdge == .bottom, lines.first == .search { lines.append(lines.removeFirst()) }
        var y = menuRect.minY + menu.headRoom + SpotTokens.menuPadding
        return lines.map { line in
            defer { y += line.advance }
            guard case .divider = line else { return PlacedLine(line: line, rect: CGRect(x: x, y: y, width: width, height: SpotTokens.menuRow)) }
            let height = SpotTokens.dividerHeight
            return PlacedLine(line: line, rect: CGRect(
                x: x + SpotTokens.menuTextInset,
                y: y + (line.advance - SpotTokens.menuRowGap - height) / 2,
                width: width - 2 * SpotTokens.menuTextInset,
                height: height
            ))
        }
    }

    public func fieldRect(of menu: ActionMenu) -> CGRect? {
        lines(of: menu).first { $0.line == .search }?.rect
    }

    public func rowRect(_ index: Int, of menu: ActionMenu) -> CGRect {
        lines(of: menu).first { $0.line == .row(index) }?.rect ?? .null
    }

    public func headRect(of menu: ActionMenu) -> CGRect {
        let menuRect = rect(of: menu)
        return CGRect(x: menuRect.minX, y: menuRect.minY, width: menuRect.width, height: min(menu.headRoom, menuRect.height))
    }

    public func row(at point: CGPoint, of menu: ActionMenu) -> Int? {
        guard case .row(let index)? = lines(of: menu).first(where: { $0.rect.contains(point) })?.line else { return nil }
        return index
    }
}
