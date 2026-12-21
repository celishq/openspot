import Foundation

extension ViewNode {
    public func isFilled(in variants: Set<Style.Variant>, part: SpotPart? = nil) -> Bool {
        guard kind == .button, (part ?? self.part)?.press == .line else { return false }
        return SpotPart.Look.fillsCardRoom(SpotPart.Look(style: style.resolved(for: variants)), grows: style.grows == true)
    }
}
