import Foundation

public enum RemoteSpot {
    static let fetchedName = "fetched"

    public static func names(_ text: String) -> Bool {
        address(of: text) != nil
    }

    public static func read(_ text: String, keptIn stores: URL, fetch: Fetch) async throws -> StoreSource {
        guard let address = address(of: text) else {
            throw SpotError.failed(1, "Openspot cannot read \(text) as a link to one spot. Give one such as https://github.com/celishq/openspot/tree/main/examples/clock.spot.")
        }
        guard address.scheme == "https" else { throw SpotError.failed(1, "Openspot fetches a spot only over https, so it cannot take \(text).") }
        if isFolder(address) {
            let link = try await GitHubStore.resolve(address.absoluteString, fetch: fetch)
            let store = GitHubStore(link: link, folder: stores.appendingPathComponent(link.folderName, isDirectory: true))
            try await store.refresh(fetch: fetch, now: RunClock().now(), force: true)
            return .github(store)
        }
        return try StoreSource(file: try await download(address, into: stores.deletingLastPathComponent().appendingPathComponent(fetchedName, isDirectory: true), fetch: fetch))
    }

    private static func address(of text: String) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        let full = trimmed.lowercased().hasPrefix("github.com/") ? "https://" + trimmed : trimmed
        guard let url = URL(string: full), ["http", "https"].contains(url.scheme?.lowercased() ?? ""), url.host() != nil else { return nil }
        if isGitHub(url) {
            let parts = url.pathComponents.filter { $0 != "/" }
            guard parts.count > 4, parts[2] == "tree" || parts[2] == "blob" else { return nil }
            guard parts.contains(where: { ($0 as NSString).pathExtension == SpotPackage.fileExtension }) else { return nil }
            guard parts[2] == "blob", url.pathExtension == SpotPackage.fileExtension else { return url }
            return URL(string: full.replacingOccurrences(of: "/blob/", with: "/raw/"))
        }
        return url.pathExtension == SpotPackage.fileExtension ? url : nil
    }

    private static func isGitHub(_ url: URL) -> Bool {
        ["github.com", "www.github.com"].contains(url.host()?.lowercased() ?? "")
    }

    private static func isFolder(_ url: URL) -> Bool {
        isGitHub(url) && url.pathComponents.dropFirst(3).first != "raw"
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
        let place = folder.appendingPathComponent(BLAKE3.hash(Data(address.absoluteString.utf8)).hex.prefix(16).description, isDirectory: true)
        try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
        let file = place.appendingPathComponent(address.lastPathComponent)
        if FileManager.default.fileExists(atPath: file.path) { try FileManager.default.removeItem(at: file) }
        try FileManager.default.moveItem(at: saved, to: file)
        return file
    }
}
