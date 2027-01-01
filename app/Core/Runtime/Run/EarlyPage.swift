struct EarlyPage {
    private static let offered = "hides"

    private let text: String
    private let blocks: [TextBlock]

    init(_ text: String) {
        self.text = text
        blocks = TextBlock.blocks(in: text)
    }

    var isWhole: Bool {
        !blocks.contains(where: Self.isLoading)
    }

    func over(_ page: String) -> String {
        let known = Set(TextBlock.blocks(in: page).compactMap(Self.id))
        let come = blocks.filter { !RootKey.starts($0) && !Self.isLoading($0) }.map { block in
            Self.id(of: block).map(known.contains) == true ? block.dropping([Self.offered], children: []) : block
        }
        return come.isEmpty ? page : FrameStream(come.map(\.text).joined(separator: "\n"), after: page).text
    }

    private static func isLoading(_ block: TextBlock) -> Bool {
        block.flag(BlockKind.loadingKey) == true
    }

    private static func id(of block: TextBlock) -> String? {
        block.fields.first?.value
    }
}
