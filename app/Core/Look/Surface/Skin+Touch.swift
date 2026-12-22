import Foundation

extension Skin {
    private static let softStrength = 0.9
    private static let airiest = 0.88
    private static let calmestRipples = 0.9

    public var touchStrength: Double {
        switch material {
        case .soft: Self.softStrength
        case .hard: self[.light]
        case .liquid: Self.calmestRipples * pow(self[.ripples] / Number.ripples.range.upperBound, 1.5)
        case .flat: 0
        }
    }

    public var flow: Double {
        guard material == .liquid else { return 0 }
        let most = Number.flow.range.upperBound
        let share = self[.flow] / most
        return most * share * share
    }

    public var airiness: Double {
        material == .soft ? self[.touch] * Self.airiest : 0
    }
}
