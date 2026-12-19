import Foundation

enum SecretShape {
    private static let tokens = [
        "(sk|rk)_(live|test)_[0-9A-Za-z]{16,}", "gh[pousr]_[0-9A-Za-z]{30,}", "github_pat_[0-9A-Za-z_]{40,}", "xox[abposr]-[0-9A-Za-z-]{20,}",
        "xapp-[0-9A-Za-z-]{20,}", "AKIA[0-9A-Z]{16}", "AIza[0-9A-Za-z_-]{35}", "sk-[0-9A-Za-z_-]{20,}", "glpat-[0-9A-Za-z_-]{20,}",
        "npm_[0-9A-Za-z]{36}", "eyJ[0-9A-Za-z_-]+\\.eyJ[0-9A-Za-z_-]+\\.[0-9A-Za-z_-]+",
    ]

    static func holds(_ text: String) -> Bool {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= 8_192 else { return false }
        if text.hasPrefix("-----BEGIN"), text.contains("PRIVATE KEY-----") { return true }
        if tokens.contains(where: { text.range(of: "^\($0)$", options: .regularExpression) != nil }) { return true }
        return isCard(text) || isIBAN(text)
    }

    static func mask(_ text: String) -> String {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if isCard(text) { return "•••• " + String(text.filter(\.isNumber).suffix(4)) }
        return String(text.prefix(4)) + "••••••" + String(text.suffix(3))
    }

    private static func isCard(_ text: String) -> Bool {
        let digits = text.filter(\.isNumber).compactMap(\.wholeNumberValue)
        guard text.allSatisfy({ $0.isNumber || $0 == " " || $0 == "-" }), (13...19).contains(digits.count) else { return false }
        let sum = digits.reversed().enumerated().reduce(0) { sum, pair in
            let doubled = pair.offset.isMultiple(of: 2) ? pair.element : pair.element * 2
            return sum + (doubled > 9 ? doubled - 9 : doubled)
        }
        return sum.isMultiple(of: 10)
    }

    private static func isIBAN(_ text: String) -> Bool {
        let code = text.replacingOccurrences(of: " ", with: "").uppercased()
        guard code.range(of: "^[A-Z]{2}[0-9]{2}[A-Z0-9]{11,30}$", options: .regularExpression) != nil else { return false }
        let moved = code.dropFirst(4) + code.prefix(4)
        let rest = moved.reduce(0) { rest, letter in
            let value = letter.wholeNumberValue ?? Int(letter.asciiValue ?? 0) - 55
            return value > 9 ? (rest * 100 + value) % 97 : (rest * 10 + value) % 97
        }
        return rest == 1
    }
}
