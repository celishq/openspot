import Foundation

struct StillText: @unchecked Sendable {
    let words: NSString

    init(_ words: NSString) {
        self.words = words.copy() as? NSString ?? ""
    }

    func isSame(as other: StillText) -> Bool {
        words.isEqual(to: other.words as String)
    }
}
