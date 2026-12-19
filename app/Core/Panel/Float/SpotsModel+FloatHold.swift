import Foundation

extension SpotsModel {
    public var isHoldingFloatKey: Bool {
        floatHold != nil
    }

    func tapFloat() -> Bool {
        guard var hold = floatHold, runs.floating.contains(hold.spot), let run = runsByID[hold.spot] else { return false }
        asOnePress { run.list.cycle(through: ScriptEntry.press.name) }
        hold.taps += 1
        floatHold = hold
        return true
    }

    func holdFloat(_ key: GlobalKey) {
        floatHold = runs.floating.contains(key.spot) ? FloatHold(spot: key.spot, since: runs.clock.now()) : nil
    }

    public func releaseFloatKey() {
        guard let hold = floatHold else { return }
        floatHold = nil
        guard runs.floating.contains(hold.spot), hold.pastes(at: runs.clock.now()) else { return }
        asOnePress {
            if !handleFloatKey(ActionKey(name: "return", isCommand: true), in: hold.spot) { _ = handleFloatKey(ActionKey(name: "return"), in: hold.spot) }
            land(hold.spot)
        }
    }
}
