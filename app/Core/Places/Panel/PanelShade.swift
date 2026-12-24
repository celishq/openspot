import Foundation

public struct PanelShade: Equatable, Sendable {
    public internal(set) var dimmed: Set<Int> = []
    public internal(set) var isOn = false
    public internal(set) var coversField = false
    public internal(set) var hidden: Set<Int> = []

    public init() {}

    init(over placements: [SpotPlacement], leaving focused: Int?, isOn: Bool) {
        dimmed = Set(placements.map(\.index).filter { $0 != focused })
        self.isOn = isOn
        coversField = placements.contains { $0.index == focused }
    }

    init(over placements: [SpotPlacement], under card: CGRect, isOn: Bool) {
        self.init(over: placements, leaving: nil, isOn: isOn)
        hidden = Set(placements.filter { $0.rect.intersects(card) }.map(\.index))
    }

    public func hides(_ index: Int) -> Bool {
        hidden.contains(index)
    }

    public func dims(_ index: Int) -> Bool {
        isOn && dimmed.contains(index)
    }
}
