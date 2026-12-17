import Foundation

extension Date {
    public func day(now: Date) -> String {
        let calendar = Calendar.current
        let style = Date.FormatStyle(locale: Locale(identifier: "en_GB"), calendar: calendar, timeZone: calendar.timeZone).day().month(.abbreviated)
        return calendar.component(.year, from: self) == calendar.component(.year, from: now) ? formatted(style) : formatted(style.year())
    }
}
