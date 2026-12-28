import Foundation
@testable import OpenspotCore

@MainActor
final class FakeTextSurface: TextSurface {
    var text: NSString = ""

    var words: String {
        text as String
    }

    func show(_ text: NSString) {
        self.text = text
    }

    func apply(_ change: TextChange) {
        text = change.applied(to: text)
    }

    func type(_ words: String, at place: Int? = nil, in file: TextFile) {
        let change = TextChange(range: NSRange(location: place ?? text.length, length: 0), words: words)
        apply(change)
        file.edited(change, in: self)
    }
}
