import Foundation

extension StoreSource {
    static let fetchedName = "fetched"

    public static func namesOneSpot(_ text: String) -> Bool {
        address(of: text, takesFolder: false) != nil
    }

    public static func namesImport(_ text: String) -> Bool {
        address(of: text, takesFolder: true) != nil
    }

    public static func read(import text: String, keptIn stores: URL, fetch: Fetch) async throws -> StoreSource {
        guard let address = address(of: text, takesFolder: true) else {
            throw SpotError.failed(1, "Openspot cannot read \(text) as a GitHub link or a link to one spot. Give one such as https://github.com/celishq/openspot/tree/main/examples.")
        }
        guard address.scheme == "https" else { throw SpotError.failed(1, "Openspot fetches a spot only over https, so it cannot take \(text).") }
        let fetched = stores.deletingLastPathComponent().appendingPathComponent(fetchedName, isDirectory: true)
        guard isFile(address) else {
            let link = try await GitHubImport.resolve(address.absoluteString, fetch: fetch)
            let found = GitHubImport(link: link, fetchedIn: fetched)
            try await found.fetch(fetch)
            return .github(found)
        }
        return try StoreSource(file: try await download(address, into: fetched, fetch: fetch))
    }

    public init(opening url: URL) throws {
        var isFolder: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isFolder), isFolder.boolValue, url.pathExtension != SpotPackage.fileExtension else {
            self = try StoreSource(file: url)
            return
        }
        self = StoreSource(url: url)
        guard !spots().isEmpty else {
            throw SpotError.failed(1, "\(url.lastPathComponent) has no spot folder, so Openspot imported nothing. Pick a folder that holds a folder such as weather.spot.")
        }
    }

    private static func address(of text: String, takesFolder: Bool) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = trimmed.lowercased().hasPrefix("github.com/") ? "https://" + trimmed : trimmed
        guard full.contains("://"), let url = URL(string: full), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host() != nil else { return nil }
        guard isGitHub(url) else { return url.pathExtension == SpotPackage.fileExtension ? url : nil }
        guard let link = GitHubLink.readings(of: full).first, takesFolder || link.isOneSpot else { return nil }
        guard url.pathComponents.dropFirst(3).first == "blob", url.pathExtension == SpotPackage.fileExtension else { return url }
        return URL(string: full.replacingOccurrences(of: "/blob/", with: "/raw/"))
    }

    private static func isGitHub(_ url: URL) -> Bool {
        ["github.com", "www.github.com"].contains(url.host()?.lowercased() ?? "")
    }

    private static func isFile(_ url: URL) -> Bool {
        !isGitHub(url) || url.pathComponents.dropFirst(3).first == "raw"
    }

    private static func download(_ address: URL, into folder: URL, fetch: Fetch) async throws -> URL {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        let request = URLRequest(url: address, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: fetch.wait)
        let saved: URL
        let response: URLResponse
        do {
            (saved, response) = try await session.download(for: request)
        } catch {
            throw SpotError.fault("Openspot cannot reach \(address.host() ?? address.absoluteString): \(error.localizedDescription)")
        }
        defer { try? FileManager.default.removeItem(at: saved) }
        guard let answer = response as? HTTPURLResponse, answer.statusCode == 200 else {
            throw SpotError.fault("\(address.host() ?? "The server") answered \((response as? HTTPURLResponse)?.statusCode ?? 0) for \(address.absoluteString).")
        }
        guard answer.url?.scheme == "https" else { throw SpotError.fault("\(address.absoluteString) led to an address that is not https, so Openspot took nothing.") }
        let size = (try FileManager.default.attributesOfItem(atPath: saved.path)[.size] as? Int) ?? 0
        guard size <= Fetch.mostLimit else { throw SpotError.fault("\(address.lastPathComponent) is over \(Fetch.mostLimit >> 20) MB, the most a spot file takes.") }
        let place = folder.appendingPathComponent(FileHash.hex(of: Data(address.absoluteString.utf8)).prefix(16).description, isDirectory: true)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let file = place.appendingPathComponent(address.lastPathComponent)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        try FileManager.default.moveItem(at: saved, to: file)
        return file
    }
}
