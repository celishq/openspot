import OpenspotCore
import SwiftUI

struct SpotCountdownSchedule: TimelineSchedule {
    let countdown: Countdown

    func entries(from start: Date, mode: TimelineScheduleMode) -> some Sequence<Date> {
        sequence(first: start) { countdown.nextTick(after: $0) }
    }
}
