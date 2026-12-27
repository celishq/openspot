import Foundation

public struct MacVersion: Comparable, Hashable, Sendable, CustomStringConvertible {
    static let pattern = "^[0-9]+(\\.[0-9]+)?$"
    static let oldest = MacVersion(major: 15)
    static let ofUndeclaredCode = MacVersion(major: 26)
    static let thisMac = MacVersion(
        major: ProcessInfo.processInfo.operatingSystemVersion.majorVersion, minor: ProcessInfo.processInfo.operatingSystemVersion.minorVersion
    )

    let major: Int
    let minor: Int

    init(major: Int, minor: Int = 0) {
        self.major = major
        self.minor = minor
    }

    init?(_ text: String) {
        guard text.range(of: Self.pattern, options: .regularExpression) != nil else { return nil }
        let parts = text.split(separator: ".").compactMap { Int($0) }
        guard let major = parts.first else { return nil }
        self.init(major: major, minor: parts.count > 1 ? parts[1] : 0)
    }

    public var description: String {
        minor == 0 ? String(major) : "\(major).\(minor)"
    }

    var isNewer: Bool {
        self > Self.thisMac
    }

    func refusal(of name: String) -> String? {
        isNewer ? "\(name) needs macOS \(self), and this Mac has macOS \(Self.thisMac)." : nil
    }

    public static func < (one: MacVersion, other: MacVersion) -> Bool {
        (one.major, one.minor) < (other.major, other.minor)
    }
}
