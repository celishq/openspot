import Foundation

public struct AccountHandle: Equatable, Sendable {
    public static let rule = "A handle has 3 to 20 of a–z, 0–9, - and _, and may end in @ and the domain of a registry, such as tony@openspot.sh."
    private static let letters = Set("abcdefghijklmnopqrstuvwxyz0123456789-_")
    private static let domainLetters = Set("abcdefghijklmnopqrstuvwxyz0123456789-.")
    private static let length = 3...20

    public let name: String
    public let domain: String?

    public init?(_ text: String, domain fallback: String? = nil) {
        let parts = text.split(separator: "@", maxSplits: 1, omittingEmptySubsequences: false).map(String.init)
        let name = parts[0]
        let domain = parts.count == 2 ? parts[1] : fallback
        guard Self.length.contains(name.count), name.allSatisfy(Self.letters.contains) else { return nil }
        if let domain, !Self.isDomain(domain) { return nil }
        self.name = name
        self.domain = domain
    }

    public var text: String {
        domain.map { "\(name)@\($0)" } ?? name
    }

    public static func isDomain(_ text: String) -> Bool {
        isLocal(text) || text.contains(".") && !text.hasPrefix(".") && !text.hasSuffix(".") && text.allSatisfy(domainLetters.contains)
    }

    static func isLocal(_ text: String) -> Bool {
        let parts = text.split(separator: ":", omittingEmptySubsequences: false)
        return parts.count == 2 && parts[0] == "localhost" && !parts[1].isEmpty && parts[1].allSatisfy { $0.isASCII && $0.isNumber }
    }

    public static func suggestion(from name: String) -> String {
        String(name.lowercased().filter(letters.contains).prefix(length.upperBound))
    }
}
