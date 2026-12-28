import Foundation

public struct TextChange: Equatable, Sendable {
    public let range: NSRange
    public let words: String

    public init(range: NSRange, words: String) {
        self.range = range
        self.words = words
    }

    public init?(from old: NSString, to new: NSString) {
        let before = Self.units(of: old)
        let after = Self.units(of: new)
        let shorter = min(before.count, after.count)
        var head = 0
        while head < shorter, before[head] == after[head] { head += 1 }
        guard head < max(before.count, after.count) else { return nil }
        if head > 0, UTF16.isLeadSurrogate(before[head - 1]) { head -= 1 }
        var tail = 0
        while tail < shorter - head, before[before.count - 1 - tail] == after[after.count - 1 - tail] { tail += 1 }
        if tail > 0, UTF16.isTrailSurrogate(before[before.count - tail]) { tail -= 1 }
        range = NSRange(location: head, length: before.count - head - tail)
        words = new.substring(with: NSRange(location: head, length: after.count - head - tail))
    }

    public func past(_ other: TextChange) -> TextChange? {
        if NSMaxRange(range) <= other.range.location { return self }
        guard range.location >= NSMaxRange(other.range) else { return nil }
        let shift = other.words.utf16.count - other.range.length
        return TextChange(range: NSRange(location: range.location + shift, length: range.length), words: words)
    }

    public func moved(_ selection: NSRange) -> NSRange {
        let shift = words.utf16.count - range.length
        if NSMaxRange(selection) <= range.location { return selection }
        if selection.location >= NSMaxRange(range) { return NSRange(location: selection.location + shift, length: selection.length) }
        return NSRange(location: range.location + words.utf16.count, length: 0)
    }

    public func applied(to text: NSString) -> NSString {
        text.replacingCharacters(in: range, with: words) as NSString
    }

    private static func units(of text: NSString) -> [unichar] {
        [unichar](unsafeUninitializedCapacity: text.length) { buffer, count in
            if let start = buffer.baseAddress { text.getCharacters(start, range: NSRange(location: 0, length: text.length)) }
            count = text.length
        }
    }
}
