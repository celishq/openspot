import Foundation

/// The dates of a file that say how new it is: when it came into its folder, when it last changed, and when the person
/// last opened it, which only Spotlight knows.
struct Stamp: Equatable {
    var added: Date
    var modified: Date
    var opened: Date?

    /// The newest of the three dates, and the word of the one it is: Added, Opened or Modified. A tie goes to the
    /// earlier word.
    var latest: (word: String, date: Date) {
        var latest = (word: "Added", date: added)
        if let opened, opened > latest.date { latest = ("Opened", opened) }
        if modified > latest.date { latest = ("Modified", modified) }
        return latest
    }
}
