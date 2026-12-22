import Foundation

struct NameRule: Sendable {
    let noun: String
    let example: String
    var barred = ["/"]

    func check(_ name: String) throws {
        guard !name.trimmingCharacters(in: .whitespaces).isEmpty else { throw SpotError.failed(1, "A \(noun) needs a name, such as `\(example)`.") }
        let refused = { (reason: String) in SpotError.failed(1, "A \(noun)'s name cannot \(reason). Pick a name such as `\(example)`.") }
        guard !barred.contains(where: name.contains) else { throw refused("hold \(barred.map { "`\($0)`" }.joined(separator: " or "))") }
        guard !name.hasPrefix(".") else { throw refused("start with `.`") }
        guard name.rangeOfCharacter(from: .newlines) == nil else { throw refused("hold a new line") }
    }

    static func free(_ base: String, from first: Int? = nil, isTaken: (String) -> Bool) -> String {
        if first == nil, !isTaken(base) { return base }
        return ((first ?? 2)...).lazy.map { "\(base) \($0)" }.first { !isTaken($0) } ?? base
    }
}
