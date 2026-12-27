import Foundation
@testable import OpenspotCore

enum DateRead {
    static func block(of words: String, now: Date, zone: TimeZone) -> String {
        TimeWords(words, languages: ["en"], locale: Locale(identifier: "en_US")).moment(now: now, zone: zone)?.block(in: zone) ?? ""
    }
}
