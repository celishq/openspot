import Foundation

extension SpotRuns {
    private static let sleepNames = [EventName.macSleep, EventName.macWake, EventName.displaySleep, EventName.displayWake]

    func watchSleep() {
        let isWanted = Self.sleepNames.contains { macWatch?.watches($0) == true }
        if isWanted, !hasQuit { sleep.start() } else { sleep.stop() }
    }

    func tell(_ events: [SleepWatch.Event]) {
        for event in events {
            switch event {
            case .sleep(let isHeld): tell(EventName.macSleep, nil, holds: isHeld)
            case .wake:
                tell(EventName.macWake, nil)
                askHeld()
            case .dark(let name): tell(EventName.displaySleep, name)
            case .lit(let name):
                tell(EventName.displayWake, name)
                askHeld()
            }
        }
    }
}
