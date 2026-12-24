import Foundation

public struct ScreenPlace: Sendable {
    public struct Screen: Sendable, Equatable {
        public let frame: CGRect
        public let area: CGRect

        public init(frame: CGRect, area: CGRect) {
            self.frame = frame
            self.area = area
        }
    }

    private let screens: [Screen]

    public init(screens: [Screen]) {
        self.screens = screens
    }

    public func origin(of size: CGSize, window: CGRect?, pointer: CGPoint) -> CGPoint? {
        guard let area = screen(window: window, pointer: pointer)?.area else { return nil }
        return CGPoint(x: (area.midX - size.width / 2).rounded(.down), y: (area.minY + (area.height - size.height) * 0.75).rounded(.down))
    }

    public func origin(of size: CGSize, keptTop top: CGPoint?, window: CGRect?, pointer: CGPoint) -> CGPoint? {
        guard let top else { return origin(of: size, window: window, pointer: pointer) }
        let middle = CGPoint(x: top.x, y: top.y - size.height / 2)
        let kept = CGPoint(x: top.x - size.width / 2, y: top.y - size.height)
        return screens.contains { $0.frame.contains(middle) } ? kept : origin(of: size, window: window, pointer: pointer)
    }

    public func origin(of size: CGSize, at anchor: FloatAnchor) -> CGPoint? {
        switch anchor {
        case .pointer(let pointer): origin(of: size, under: pointer)
        case .menuItem(let item): origin(ofDropdown: size, under: item)
        case .caret(let caret): origin(ofCaret: size, under: caret)
        }
    }

    private func origin(of size: CGSize, under pointer: CGPoint) -> CGPoint? {
        guard let area = screen(window: nil, pointer: pointer)?.area else { return nil }
        let x = min(max(pointer.x - size.width / 2, area.minX), area.maxX - size.width)
        let y = min(max(pointer.y - size.height / 2, area.minY), area.maxY - size.height)
        return CGPoint(x: x.rounded(.down), y: y.rounded(.down))
    }

    private func origin(ofCaret size: CGSize, under caret: CGRect) -> CGPoint? {
        guard let area = (screens.first { $0.frame.intersects(caret) } ?? screens.first)?.area else { return nil }
        let x = min(max(caret.minX, area.minX), area.maxX - size.width)
        let below = caret.minY - SpotTokens.dropdownGap - size.height
        let y = below >= area.minY ? below : min(caret.maxY + SpotTokens.dropdownGap, area.maxY - size.height)
        return CGPoint(x: x.rounded(.down), y: y.rounded(.down))
    }

    private func origin(ofDropdown size: CGSize, under item: CGRect) -> CGPoint? {
        guard let area = (screens.first { $0.frame.intersects(item) } ?? screens.first)?.area else { return nil }
        let x = min(max(item.minX, area.minX), area.maxX - size.width)
        let y = max(area.maxY - SpotTokens.dropdownGap - size.height, area.minY)
        return CGPoint(x: x.rounded(.down), y: y.rounded(.down))
    }

    public func origin(ofToast size: CGSize, inset: CGFloat, under item: CGRect?, window: CGRect?, pointer: CGPoint) -> CGPoint? {
        guard let anchor = toastAnchor(inset: inset, under: item, window: window, pointer: pointer) else { return nil }
        let x = item == nil ? anchor.midX - size.width / 2 : min(max(anchor.midX - size.width / 2, anchor.area.minX), anchor.area.maxX - size.width)
        return CGPoint(x: x.rounded(.down), y: (anchor.top - size.height).rounded(.down))
    }

    public func toastAnchor(inset: CGFloat, under item: CGRect?, window: CGRect?, pointer: CGPoint) -> ToastAnchor? {
        guard let target = screen(window: window, pointer: pointer) else { return nil }
        let lift = inset - SpotTokens.toastGap
        let area = target.area
        guard let item, let home = screens.first(where: { $0.frame.intersects(item) }) else {
            return ToastAnchor(midX: area.midX, top: area.maxY + lift, area: area)
        }
        let isHome = home.frame == target.frame
        let midX = isHome ? item.midX : item.midX + target.frame.maxX - home.frame.maxX
        let top = isHome ? item.minY : area.maxY
        return ToastAnchor(midX: midX, top: top + lift, area: area)
    }

    public static func toastWindow(panel: CGRect?, isPanelShown: Bool, isAppInFront: Bool, front: () -> CGRect?) -> CGRect? {
        if let panel, isPanelShown { return panel }
        return front() ?? (isAppInFront ? panel : nil)
    }

    func area(holding window: CGRect) -> CGRect? {
        screen(window: window, pointer: window.origin)?.area
    }

    private func screen(window: CGRect?, pointer: CGPoint) -> Screen? {
        if let window, let holding = screens.max(by: { Self.share(of: window, on: $0) < Self.share(of: window, on: $1) }),
           Self.share(of: window, on: holding) > 0 {
            return holding
        }
        return screens.first { $0.frame.contains(pointer) } ?? screens.first
    }

    private static func share(of window: CGRect, on screen: Screen) -> CGFloat {
        let part = window.intersection(screen.frame)
        return part.isNull ? 0 : part.width * part.height
    }

    public static func frame(ofBounds bounds: CGRect, mainHeight: CGFloat) -> CGRect {
        CGRect(x: bounds.minX, y: mainHeight - bounds.maxY, width: bounds.width, height: bounds.height)
    }
}
