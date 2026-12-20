import Foundation

struct AlertServer: Sendable {
    private static let path = "/alerts"
    private static let senders = "/alerts/senders"

    let fetch: Fetch
    let account: AccountStore

    func address(of token: String) -> String {
        fetch.servers.api + Self.path + "/" + token
    }

    func addSender(_ name: String) async throws -> String {
        let answer = try await call(Self.senders, method: "POST", body: ["name": name])
        guard let token = TextBlock.blocks(in: answer).first?.value("token") else { throw SpotError.failed(1, "The server gave no token for \(name).") }
        return token
    }

    func senders() async throws -> [SenderRecord] {
        TextBlock.blocks(in: try await call(Self.senders, method: "GET")).compactMap(SenderRecord.init)
    }

    func removeSender(_ name: String) async throws {
        _ = try await call(Self.senders + "/" + Self.part(name), method: "DELETE")
    }

    func notify(_ isOn: Bool, of name: String) async throws {
        _ = try await call(Self.senders + "/" + Self.part(name), method: "POST", body: ["notify": String(isOn)])
    }

    func alerts() async throws -> [PanelAlert] {
        TextBlock.blocks(in: try await call(Self.path, method: "GET")).compactMap(Self.alert)
    }

    func answer(_ key: String, with answer: String) async throws {
        _ = try await call(Self.path + "/" + Self.part(key) + "/answer", method: "POST", text: answer, ending: [404, 409])
    }

    func readAccount() throws -> String? {
        try account.key()?.publicKey
    }

    private static func alert(of block: TextBlock) -> PanelAlert? {
        guard let key = block.value("item"), let due = block.value("due").flatMap(Self.date) else { return nil }
        let notice = Notice(title: block.value("title"), detail: block.value("detail"), icon: block.value("icon"), view: block.value("view"))
        let source = PanelAlert.Source(notice: notice, approve: block.value("approve"), reject: block.value("reject"), form: block.value("form"), sender: block.value("from"), remote: key, notifies: block.value("notify") == "true", due: due)
        return try? PanelAlert(source, at: due)
    }

    private static func date(_ text: String) -> Date? {
        (try? Date(text, strategy: .iso8601)) ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }

    private func call(_ path: String, method: String, body fields: KeyValuePairs<String, String>) async throws -> String {
        try await call(path, method: method, text: TextBlock(fields: fields.map { TextBlock.Field(key: $0.key, value: $0.value) }).text)
    }

    private func call(_ path: String, method: String, text body: String? = nil, ending: Set<Int> = []) async throws -> String {
        let session = fetch.session()
        defer { session.finishTasksAndInvalidate() }
        let url = fetch.servers.api + path
        let hosts = Set([URL(string: url).flatMap(Server.init(url:)).flatMap { AuthorizedHost(text: $0.host) }].compactMap { $0 })
        let answer = await fetch.answer(url, method: method, headers: body == nil ? [:] : ["Content-Type": "text/plain; charset=utf-8"], body: body, in: session, authorize: .reading(hosts, as: account))
        switch answer {
        case .answered(let status, _, _, let text) where (200..<300).contains(status) || ending.contains(status):
            return text
        case .answered(let status, _, _, let text):
            throw SpotError.failed(1, Server(text: fetch.servers.api)?.refusal(status: status, body: text) ?? "The server answered \(status).")
        case .failed(_, let why):
            throw SpotError.failed(1, why)
        }
    }

    private static func part(_ name: String) -> String {
        name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed.subtracting(CharacterSet(charactersIn: "/"))) ?? name
    }
}
