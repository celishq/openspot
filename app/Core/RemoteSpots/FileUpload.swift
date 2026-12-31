import Foundation

struct FileUpload: Sendable {
    private struct Link: Decodable {
        let url: String
        let headers: [String: String]
        let file: String
    }

    let remote: RemoteSpot
    let action: String
    let input: String
    let authorization: Authorization?

    init?(spot: Spot, action: String, input: String, account: Account?, servers: ServerChoice) {
        guard let remote = spot.remoteSpot else { return nil }
        self.remote = remote
        self.action = action
        self.input = input
        authorization = remote.authorization(for: spot, account: account, servers: servers)
    }

    static func isText(_ value: String) -> Bool {
        value.hasPrefix("upload:")
    }

    @concurrent
    func send(_ path: String, as type: String, through fetch: Fetch, in session: URLSession, hears: @escaping @Sendable (Double) -> Void) async throws -> String {
        let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
        guard let size = try FileManager.default.attributesOfItem(atPath: file.path)[.size] as? Int else { throw SpotError.failed(1, "Openspot can't read this file.") }
        let link = try await link(name: URL(fileURLWithPath: path).lastPathComponent, size: size, type: type, through: fetch, in: session)
        guard let url = URL(string: link.url), ServerAddress(url: url) != nil else {
            throw SpotError.failed(1, "\(remote.host) gave an address for the file that is not https.")
        }
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        for (name, value) in link.headers { request.setValue(value, forHTTPHeaderField: name) }
        let host = url.host() ?? ""
        do {
            let (_, response) = try await session.upload(for: request, fromFile: file, delegate: UploadProgress(hears: hears))
            let status = (response as? HTTPURLResponse)?.statusCode ?? 0
            guard (200..<300).contains(status) else { throw SpotError.failed(1, "The storage at \(host) refused it with \(status).") }
        } catch let error as URLError {
            throw SpotError.failed(1, error.code == .notConnectedToInternet ? "The Mac is offline." : "It did not reach \(host): \(error.localizedDescription)")
        }
        return link.file
    }

    private func link(name: String, size: Int, type: String, through fetch: Fetch, in session: URLSession) async throws -> Link {
        let body = TextBlock(fields: [("arg", action), ("input", input), ("name", name), ("size", String(size)), ("type", type)].map { .init(key: $0.0, value: $0.1) }).text
        switch await remote.server.answer("\(Server.spotsPath)/\(remote.id)/files", method: "POST", headers: ["Content-Type": "text/plain; charset=utf-8"], body: body, through: fetch, in: session, authorize: authorization).answer {
        case .answered(200, _, _, let answer):
            guard let link = try? JSONDecoder().decode(Link.self, from: Data(answer.utf8)) else { throw SpotError.failed(1, "\(remote.host) gave no address for the file.") }
            return link
        case .answered(let status, _, _, let answer): throw SpotError.failed(1, remote.server.refusal(status: status, body: answer))
        case .failed(_, let why): throw SpotError.failed(1, why)
        }
    }
}
