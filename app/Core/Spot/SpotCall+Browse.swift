import Foundation

extension SpotCall {
    static func browse(_ text: String, through fetch: Fetch) async -> CommandAnswer {
        guard let server = SpotAddress(server: text) else {
            return CommandAnswer(errors: "Openspot reads a server only over https, or http on localhost, such as https://example.com, and got \(text).\n", code: 2)
        }
        do {
            let blocks = TextBlock.blocks(in: try await server.read(SpotAddress.folder, through: fetch)).map { block in
                guard block.fields.first?.key == BlockKind.item.word, let id = block.fields.first?.value, let spot = server.spot(id) else { return block }
                return TextBlock(fields: block.fields + [.init(key: "action", value: "spot add \(spot.url.absoluteString)")])
            }
            return CommandAnswer(output: blocks.map(\.text).joined(separator: "\n"))
        } catch {
            return CommandAnswer(failure: error)
        }
    }
}
