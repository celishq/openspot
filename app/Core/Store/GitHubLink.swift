import Foundation

public struct GitHubLink: Hashable, Sendable {
    public let owner: String
    public let repo: String
    public let ref: String?
    public let path: String

    public init(owner: String, repo: String, ref: String? = nil, path: String = "") {
        self.owner = owner
        self.repo = repo
        self.ref = ref
        self.path = path
    }

    public static func readings(of text: String) -> [GitHubLink] {
        var rest = text.trimmingCharacters(in: .whitespacesAndNewlines)
        for prefix in ["https://", "http://"] where rest.lowercased().hasPrefix(prefix) { rest.removeFirst(prefix.count) }
        for prefix in ["www.github.com/", "github.com/"] where rest.lowercased().hasPrefix(prefix) { rest.removeFirst(prefix.count) }
        let isAddress = rest.count < text.trimmingCharacters(in: .whitespacesAndNewlines).count
        if let cut = rest.firstIndex(where: { $0 == "?" || $0 == "#" }) { rest = String(rest[..<cut]) }
        var parts = rest.split(separator: "/").map(String.init)
        guard parts.count >= 2, !rest.hasPrefix("/"), !rest.hasPrefix("~"), isAddress || !rest.contains(":") else { return [] }
        let owner = parts.removeFirst()
        var repo = parts.removeFirst()
        if repo.hasSuffix(".git") { repo.removeLast(4) }
        guard [owner, repo].allSatisfy(isName) else { return [] }
        guard let kind = parts.first, ["tree", "blob"].contains(kind), parts.count > 1 else {
            return [GitHubLink(owner: owner, repo: repo, path: Self.path(parts))]
        }
        parts.removeFirst()
        if kind == "blob", parts.count > 1, (parts[parts.count - 1] as NSString).pathExtension != SpotPackage.fileExtension { parts.removeLast() }
        return (1...parts.count).map { count in
            GitHubLink(owner: owner, repo: repo, ref: parts.prefix(count).joined(separator: "/"), path: Self.path(Array(parts.dropFirst(count))))
        }
    }

    private static func isName(_ text: String) -> Bool {
        !text.isEmpty && !text.hasPrefix(".") && text.allSatisfy { $0.isLetter || $0.isNumber || "-_.".contains($0) }
    }

    private static func path(_ parts: [String]) -> String {
        var kept: [String] = []
        for part in parts {
            kept.append(part)
            if (part as NSString).pathExtension == SpotPackage.fileExtension { break }
        }
        return kept.joined(separator: "/")
    }

    public var text: String {
        ["\(owner)/\(repo)", ref.map { "tree/\($0)" }, path.isEmpty ? nil : path].compactMap { $0 }.joined(separator: "/")
    }

    public init?(recorded text: String) {
        var rest = Substring(text)
        var path = ""
        if let colon = rest.firstIndex(of: ":") {
            path = String(rest[rest.index(after: colon)...])
            rest = rest[..<colon]
        }
        var ref: String?
        if let at = rest.firstIndex(of: "@") {
            ref = String(rest[rest.index(after: at)...])
            rest = rest[..<at]
        }
        let parts = rest.split(separator: "/").map(String.init)
        guard parts.count == 2 else { return nil }
        self.init(owner: parts[0], repo: parts[1], ref: ref, path: path)
    }

    var recorded: String {
        "\(owner)/\(repo)" + (ref.map { "@\($0)" } ?? "") + (path.isEmpty ? "" : ":\(path)")
    }

    public func narrowed(to folder: String) -> GitHubLink {
        let parts = (path + "/" + folder.trimmingCharacters(in: .whitespacesAndNewlines)).split(separator: "/").map(String.init)
        return GitHubLink(owner: owner, repo: repo, ref: ref, path: Self.path(parts))
    }

    public var summary: String {
        (["\(owner)/\(repo)"] + (path.isEmpty ? [] : [path]) + [ref.map { "branch \($0)" } ?? "default branch"]).joined(separator: " · ")
    }

    public var address: String {
        "https://github.com/" + (ref == nil && !path.isEmpty ? "\(owner)/\(repo)/tree/HEAD/\(path)" : text)
    }

    var isOneSpot: Bool {
        (path as NSString).pathExtension == SpotPackage.fileExtension
    }

    public var name: String {
        path.isEmpty ? repo : "\(repo) · \((path as NSString).lastPathComponent)"
    }

    var folderName: String {
        ([owner, repo] + path.split(separator: "/").map(String.init) + (ref.map { ["at", $0] } ?? []))
            .joined(separator: "-").map { $0.isLetter || $0.isNumber || "-_.".contains($0) ? $0 : "-" }.reduce(into: "") { $0.append($1) }
    }

    var commitAddress: URL {
        URL(string: "https://api.github.com/repos/\(owner)/\(repo)/commits/\(Self.escaped(ref ?? "HEAD"))")!
    }

    func archiveAddress(at commit: String) -> URL {
        URL(string: "https://codeload.github.com/\(owner)/\(repo)/tar.gz/\(commit)")!
    }

    private static func escaped(_ ref: String) -> String {
        ref.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? ref
    }
}
