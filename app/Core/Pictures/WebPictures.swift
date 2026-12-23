import Foundation

public actor WebPictures {
    public static let shared = WebPictures(folder: cacheFolder, fetch: { try await download($0, in: session) })
    static let byteLimit = 8 << 20
    static let folderLimit = 64 << 20

    private static let cacheFolder = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        .appendingPathComponent(Bundle.main.bundleIdentifier ?? "openspot").appendingPathComponent("pictures")
    private static let limitMark = "sites="
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        return URLSession(configuration: configuration)
    }()

    private let folder: CappedFolder
    private let fetch: @Sendable (URL) async throws -> Data
    private var loads: [String: Task<String?, Never>] = [:]

    init(folder: URL, limit: Int = folderLimit, fetch: @escaping @Sendable (URL) async throws -> Data) {
        self.folder = CappedFolder(url: folder, limit: limit)
        self.fetch = fetch
    }

    public nonisolated static func isWeb(_ text: String) -> Bool {
        text.hasPrefix("https://") && URL(string: text)?.host != nil
    }

    nonisolated static func limited(_ address: String, to sites: [String]) -> String {
        let bare = address.prefix { $0 != "#" }
        let ending = URL(string: String(bare))?.lastPathComponent ?? ""
        return "\(bare)#\(limitMark)\(sites.joined(separator: ","))/\(ending)"
    }

    nonisolated static func sites(of url: URL) -> [String]? {
        guard let fragment = url.fragment(), fragment.hasPrefix(limitMark) else { return nil }
        return fragment.dropFirst(limitMark.count).prefix { $0 != "/" }.split(separator: ",").map(String.init)
    }

    public nonisolated static func named(in frame: String) -> [String] {
        TextBlock.blocks(in: frame).compactMap { $0.value("icon") }.filter(isWeb)
    }

    public func path(of text: String) async -> String? {
        guard Self.isWeb(text), let url = URL(string: text) else { return text }
        let file = folder.file(of: url.absoluteString, kind: url.pathExtension)
        if folder.has(file) { return file.path }
        if let load = loads[text] { return await load.value }
        let load = Task { await keep(url, at: file) }
        loads[text] = load
        let path = await load.value
        loads[text] = nil
        return path
    }

    private func keep(_ url: URL, at file: URL) async -> String? {
        guard let data = try? await fetch(url), !data.isEmpty, data.count <= Self.byteLimit else { return nil }
        do {
            try folder.write(data, to: file)
            return file.path
        } catch {
            return nil
        }
    }

    static func download(_ url: URL, in session: URLSession) async throws -> Data {
        let (data, response) = try await session.data(from: url, delegate: sites(of: url).map { SiteRedirects(within: .sites(Set($0))) })
        guard let answer = response as? HTTPURLResponse, answer.statusCode == 200, answer.mimeType?.hasPrefix("image/") == true else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}
