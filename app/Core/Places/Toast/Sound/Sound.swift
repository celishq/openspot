import Foundation

public enum Sound: Equatable, Sendable {
    case silence
    case system(String)
    case file(String)

    static let systemNames = ["Basso", "Blow", "Bottle", "Frog", "Funk", "Glass", "Hero", "Morse", "Ping", "Pop", "Purr", "Sosumi", "Submarine", "Tink"]
    public static let standard = Sound.system("Glass")
    private static let silent = "None"
    static let names = [silent] + systemNames

    public init?(text: String) {
        if text.hasPrefix("/") {
            self = .file(text)
        } else if let name = Self.names.first(where: { $0.caseInsensitiveCompare(text) == .orderedSame }) {
            self = name == Self.silent ? .silence : .system(name)
        } else {
            return nil
        }
    }

    public var text: String {
        switch self {
        case .silence: Self.silent
        case .system(let name): name
        case .file(let path): path
        }
    }

    public var name: String {
        if case .file(let path) = self { (path as NSString).lastPathComponent } else { text }
    }

    public var file: URL? {
        switch self {
        case .silence: nil
        case .system(let name): URL(fileURLWithPath: "/System/Library/Sounds/\(name).aiff")
        case .file(let path): URL(fileURLWithPath: path)
        }
    }
}
