import OpenspotCore
import SwiftUI

struct SpotTimeLeftSchedule: TimelineSchedule {
    let left: TimeLeft

    func entries(from start: Date, mode: TimelineScheduleMode) -> some Sequence<Date> {
        sequence(first: start) { left.nextTick(after: $0) }
    }
}
