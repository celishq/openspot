import Foundation

extension NSString {
    public func end(ofLine line: Int) -> Int {
        var end = 0
        for number in 1...max(line, 1) {
            let start = number == 1 ? 0 : end + 1
            guard start <= length else { return length }
            let next = range(of: "\n", options: .literal, range: NSRange(location: start, length: length - start))
            guard next.location != NSNotFound else { return length }
            end = next.location
        }
        return end
    }
}
