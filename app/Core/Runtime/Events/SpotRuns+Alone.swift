import Foundation

extension SpotRuns {
    func askHeld() {
        grants.takeHeld().forEach(onHeldRun)
    }

    func tell(_ name: String, _ value: String?, holds: Bool = false, to hears: (Spot) -> Bool = { _ in true }) {
        grants.schedule.readOnce()
        for sheet in byID.values where sheet.spot.triggers.runs(name, value: value) && hears(sheet.spot) {
            let id = sheet.spot.id
            guard grants.mayRunAlone(id) else {
                grants.hold([id])
                if name != EventName.macSleep, name != EventName.displaySleep { askHeld() }
                continue
            }
            let message = ScriptEntry.event(name).message(value.map { [$0] } ?? [])
            let hold = holds ? sleep.hold : nil
            hold?.waiting += 1
            sheet.trigger(message, key: name) { [weak self, weak sheet] _ in
                if let hold { self?.sleep.release(hold) }
                if sheet?.isWanted == true { sheet?.showOnce() }
            }
        }
    }
}
