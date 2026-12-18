import Foundation

extension SpotCall {
    static let browseWait: TimeInterval = 4

    static func browse(_ text: String, through fetch: Fetch, signingTo hosts: Set<AuthorizedHost>, as account: AccountStore) async -> CommandAnswer {
        let fetch = fetch.waiting(browseWait)
        if let remote = try? RemoteSpot(text: text) { return await browse(remote, through: fetch, signingTo: hosts, as: account) }
        guard let server = Server(text: text) else {
            return CommandAnswer(errors: "Openspot reads a server only over https, or http on localhost, such as https://example.com, and got \(text).\n", code: 2)
        }
        do {
            let spots = TextBlock.blocks(in: try await server.read(Server.spotsPath, through: fetch, signingTo: hosts, as: account)).compactMap { block -> TextBlock? in
                guard block.fields.first?.key == BlockKind.item.word, let remote = block.fields.first.flatMap({ server.spot($0.value) }) else { return nil }
                return TextBlock(fields: [.init(key: BlockKind.item.word, value: remote.url.absoluteString)] + block.fields.dropFirst())
            }
            let head = TextBlock("frame", "", [("title", server.host)])
            return CommandAnswer(output: ([head] + spots).map(\.text).joined(separator: "\n"))
        } catch {
            return CommandAnswer(failure: error)
        }
    }

    private static func browse(_ remote: RemoteSpot, through fetch: Fetch, signingTo hosts: Set<AuthorizedHost>, as account: AccountStore) async -> CommandAnswer {
        do {
            let manifest = Manifest(text: try await remote.manifestText(through: fetch, signingTo: hosts, as: account), folder: remote.id)
            let spot = TextBlock(fields: [.init(key: BlockKind.item.word, value: remote.url.absoluteString), .init(key: "title", value: manifest.title ?? remote.id)] + (manifest.detail.map { [.init(key: "detail", value: $0)] } ?? []))
            let fields = manifest.settings.flatMap { setting in
                let name = "setting.\(setting.id)"
                let field = TextBlock(fields: [.init(key: "field", value: name), .init(key: "title", value: setting.title), .init(key: "type", value: setting.parameter.type.name)] + (setting.defaultValue.map { [.init(key: "value", value: $0)] } ?? []))
                return [field] + setting.options.map { TextBlock(fields: [.init(key: "option", value: $0), .init(key: "parent", value: name), .init(key: "title", value: $0)]) }
            }
            return CommandAnswer(output: ([spot] + fields).map(\.text).joined(separator: "\n"))
        } catch {
            return CommandAnswer(failure: error)
        }
    }
}
