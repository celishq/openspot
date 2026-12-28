import Foundation

extension SpotsModel {
    public var isHoldingFloatKey: Bool {
        floatHold != nil
    }

    func tapFloat() -> Bool {
        guard var hold = floatHold, runs.floating.contains(hold.spot), let run = runsByID[hold.spot] else { return false }
        asOnePress { run.list.moveOrScroll(by: 1) }
        hold.taps += 1
        floatHold = hold
        return true
    }

    func holdFloat(_ key: GlobalKey) {
        floatHold = runs.floating.contains(key.spot) ? FloatHold(spot: key.spot, since: runs.clock.now()) : nil
        if floatHold != nil { cycleFloat() }
    }

    func cycleFloat() {
        floatCycle?.cancel()
        floatCycle = Task { [weak self, sleep = runs.clock.sleep] in
            var pause = FloatHold.cycleDelay
            while (try? await sleep(.seconds(pause), nil)) != nil, !Task.isCancelled, let self, let hold = floatHold {
                pause = FloatHold.cyclePause
                if runs.floating.contains(hold.spot), runsByID[hold.spot]?.list.shown.isEmpty == true { continue }
                guard tapFloat() else { return }
            }
        }
    }

    public func liftFloatKey() {
        floatCycle?.cancel()
        floatCycle = nil
    }

    public func releaseFloatKey() {
        liftFloatKey()
        guard let hold = floatHold else { return }
        floatHold = nil
        guard runs.floating.contains(hold.spot), runsByID[hold.spot]?.selectedItem != nil, hold.pastes(at: runs.clock.now()) else { return }
        asOnePress {
            if !handleFloatKey(ActionKey(name: "return", isCommand: true), in: hold.spot) { _ = handleFloatKey(ActionKey(name: "return"), in: hold.spot) }
            land(hold.spot)
        }
    }
}
