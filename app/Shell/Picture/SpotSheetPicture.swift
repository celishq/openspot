import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum SpotSheetPicture {
    private static let settle = 0.5
    private static let margin = SpotPictureStage<Color>.margin

    static func run(text: String, path: String, view source: String? = nil, spot: Spot? = nil, isLight: Bool = false) -> Never {
        SpotPicture.start(isLight: isLight)
        let file = source.map { URL(fileURLWithPath: $0) }
        SpotViews.ownFile = file
        let kinds = spot?.kinds ?? file.map { BlockKind.kinds(views: [$0.deletingPathExtension().lastPathComponent: $0.path]) } ?? BlockKind.all
        let output = Frame(text: text, kinds: kinds, pictures: .anySite)
        let sheet = StillSheet(output: output, variants: [.sheet, isLight ? .light : .dark])
        guard sheet.panel.holdsParts || !output.items.isEmpty else {
            FileHandle.standardError.write(Data("The sheet has no blocks and no items.\n".utf8))
            exit(1)
        }
        let size = sheet.size
        let named = output.root?.value("title")
        let title = named ?? spot?.name ?? "Sheet"
        let detail = output.root?.fields.first { $0.key == RootKey.detail.rawValue }?.value
        let subtitle = named == nil && detail != "" ? spot?.subtitle ?? (spot == nil ? "Preview" : "") : detail ?? ""
        let preview = SpotSheetPreview(sheet: sheet, title: title, subtitle: subtitle, symbol: spot?.symbol ?? "square.dashed", seed: URL(fileURLWithPath: path).lastPathComponent)
        let picture = SpotPicture(of: preview.padding(margin), size: CGSize(width: size.width + 2 * margin, height: size.height + 2 * margin), path: path)
        Task { @MainActor in
            for node in output.tree.nodes.values.compactMap(\.source) { await SpotViews.shared.load(node) }
            for picture in WebPictures.named(in: text) { _ = await WebPictures.shared.path(of: picture) }
            picture.save(after: settle)
        }
        NSApplication.shared.run()
        exit(0)
    }
}
