import Foundation

public struct DeepLink: Equatable, Sendable {
    public static let schemes: Set<String> = ["openspot", "openspot-nightly"]

    public let words: [String]

    public init?(url: URL) {
        guard let scheme = url.scheme?.lowercased(), Self.schemes.contains(scheme),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        let path = ([parts.host ?? ""] + parts.path.split(separator: "/").map(String.init)).filter { !$0.isEmpty }
        let value = { (name: String) in parts.queryItems?.first { $0.name == name }?.value.flatMap { $0.isEmpty || $0.hasPrefix("-") ? nil : $0 } }
        guard path.dropFirst().allSatisfy(Self.isID) else { return nil }
        switch (path.first, path.count) {
        case ("store", 1): words = ["store", "open"] + (value("search").map { ["--search", $0] } ?? [])
        case ("store", 2): words = ["store", "open", path[1]]
        case ("spot", 2): words = ["spot", "open", path[1]]
        case ("install", 1):
            guard let from = value("from"), StoreSource.namesOneSpot(from) else { return nil }
            words = ["store", "open", "--file", from]
        default: return nil
        }
    }

    public var isInstall: Bool {
        words.contains("--file")
    }

    public func follow(in api: CommandAPI, folder: String) async -> CommandAnswer {
        guard let work = api.work(for: CommandRequest(arguments: words, folder: folder), input: { "" }) else {
            return CommandAnswer(failure: SpotError.failed(2, "Openspot cannot open this link."))
        }
        return await work()
    }

    private static func isID(_ word: String) -> Bool {
        guard let first = word.first, first.isASCII, first.isLetter || first.isNumber else { return false }
        return word.allSatisfy { ($0.isLetter || $0.isNumber) && $0.isASCII || "-_".contains($0) }
    }
}
