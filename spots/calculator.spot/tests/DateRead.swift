import Foundation

/// What `openspot date read` prints for the clock of the tests, read by the app's own time words, which run.sh builds in.
enum DateRead {
    /// The block of the date that the whole text names, item, time and at, or nothing.
    static func block(of words: String, now: Date, zone: TimeZone) -> String {
        TimeWords(words, languages: ["en"], locale: Locale(identifier: "en_US")).moment(now: now, zone: zone)?.block(in: zone) ?? ""
    }
}
