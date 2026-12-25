import Foundation
import OpenspotCore

struct SpotCalendarApp: MacCalendar {
    private static let limit: TimeInterval = 120
    private static let script = [
        "on run argv",
        "set theDay to current date",
        "set day of theDay to 1",
        "set year of theDay to (item 1 of argv) as integer",
        "set month of theDay to (item 2 of argv) as integer",
        "set day of theDay to (item 3 of argv) as integer",
        "set time of theDay to (item 4 of argv) as integer",
        "tell application \"Calendar\"",
        "activate",
        "switch view to day view",
        "view calendar at theDay",
        "end tell",
        "end run"
    ]

    func store() -> any EventStore {
        SpotEventStore()
    }

    func show(_ time: Date) async throws {
        let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: time)
        let seconds = (parts.hour ?? 0) * 3600 + (parts.minute ?? 0) * 60
        let arguments = Self.script.flatMap { ["-e", $0] } + [parts.year, parts.month, parts.day, seconds].map { String($0 ?? 0) }
        _ = try await ScriptProcess.output(url: URL(fileURLWithPath: "/usr/bin/osascript"), arguments: arguments, limit: Self.limit)
    }
}
