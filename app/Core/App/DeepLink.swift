import Foundation

public enum DeepLink: Equatable, Sendable {
    case store(id: String?, search: String?)
    case spot(String)
    case install(from: String)

    public static let schemes: Set<String> = ["openspot", "openspot-nightly"]

    public init?(url: URL) {
        guard let scheme = url.scheme?.lowercased(), Self.schemes.contains(scheme),
              let parts = URLComponents(url: url, resolvingAgainstBaseURL: false)
        else { return nil }
        let words = ([parts.host ?? ""] + parts.path.split(separator: "/").map(String.init)).filter { !$0.isEmpty }
        let value = { (name: String) in parts.queryItems?.first { $0.name == name }?.value.flatMap { $0.isEmpty ? nil : $0 } }
        guard words.dropFirst().allSatisfy(Self.isID) else { return nil }
        switch (words.first, words.count) {
        case ("store", 1): self = .store(id: nil, search: value("search"))
        case ("store", 2): self = .store(id: words[1], search: nil)
        case ("spot", 2): self = .spot(words[1])
        case ("install", 1):
            guard let from = value("from"), StoreSource.namesOneSpot(from) else { return nil }
            self = .install(from: from)
        default: return nil
        }
    }

    public func follow(_ app: any RunningApp) async -> Bool {
        switch self {
        case .store(let id, let search): await app.openStore(id, search: search)
        case .spot(let id): await app.open(FlowSheet(spot: id))
        case .install(let from): await app.openStore(source: from)
        }
    }

    private static func isID(_ word: String) -> Bool {
        !word.isEmpty && word.allSatisfy { ($0.isLetter || $0.isNumber) && $0.isASCII || "-_".contains($0) }
    }
}
