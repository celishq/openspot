import Foundation

public struct CarriedSheet: Equatable, Sendable {
    static let limit = 16

    public let route: String
    public let frame: Frame

    init?(text: String, kinds: [BlockKind], pictures: SiteReach, declared: [Manifest.Action] = []) {
        guard let route = Self.route(of: text) else { return nil }
        self.route = route
        frame = Frame(grouped: Frame.grouping(pictures.admitted(TextBlock.blocks(in: text)).map { $0.taking(from: declared) }), kinds: kinds)
    }

    static func texts(in blocks: [TextBlock]) -> [String] {
        Array((head(of: blocks)?.values(RootKey.sheet) ?? []).prefix(limit))
    }

    static func dropped(from block: TextBlock) -> TextBlock {
        holds(block) ? block.dropping([RootKey.sheet.rawValue], children: block.children) : block
    }

    static func faults(in blocks: [TextBlock], kinds: [BlockKind], isApp: Bool) -> [String] {
        let texts = head(of: blocks)?.values(RootKey.sheet) ?? []
        let excess = texts.count > limit ? ["the root has \(texts.count) sheets, and takes \(limit) at most"] : []
        return excess + texts.flatMap { text in
            guard let route = route(of: text) else { return ["a sheet of the root names no route. Start it with frame=<route>"] }
            let nested = TextBlock.blocks(in: text)
            let inner = Self.texts(in: nested).isEmpty ? [] : ["the sheet \(route) carries a sheet of its own, which Openspot doesn't read"]
            return inner + FrameCheck(text: text, kinds: kinds, isApp: isApp).partFaults.map { "in the sheet \(route), \($0)" }
        }
    }

    private static func head(of blocks: [TextBlock]) -> TextBlock? {
        blocks.first(where: RootKey.starts).flatMap { holds($0) ? $0 : nil }
    }

    private static func holds(_ block: TextBlock) -> Bool {
        block.fields.first?.key == RootKey.frame.rawValue && block.fields.contains { $0.key == RootKey.sheet.rawValue }
    }

    private static func route(of text: String) -> String? {
        TextBlock.blocks(in: text).first.flatMap { block in
            block.fields.first?.key == RootKey.frame.rawValue ? block.value(RootKey.frame) : nil
        }
    }
}
