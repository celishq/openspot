import Foundation

extension SpotCall {
    static func browse(_ text: String, through fetch: Fetch) async -> CommandAnswer {
        guard let server = Server(text: text) else {
            return CommandAnswer(errors: "Openspot reads a server only over https, or http on localhost, such as https://example.com, and got \(text).\n", code: 2)
        }
        do {
            let blocks = TextBlock.blocks(in: try await server.read(Server.folder, through: fetch)).map { block in
                guard block.fields.first?.key == BlockKind.item.word, let portal = block.fields.first.flatMap({ server.portal($0.value) }) else { return block }
                return TextBlock(fields: [.init(key: BlockKind.item.word, value: portal.url.absoluteString)] + block.fields.dropFirst())
            }
            return CommandAnswer(output: blocks.map(\.text).joined(separator: "\n"))
        } catch {
            return CommandAnswer(failure: error)
        }
    }
}
