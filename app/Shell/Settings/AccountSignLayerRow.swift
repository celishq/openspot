import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct AccountSignLayerRow: PageView {
    let book: SettingsBook
    let key: String
    let chop: Chop
    let layer: ChopLayer
    @State private var isTargeted = false

    var body: some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            AccountSignLayerTile(key: key, chop: chop, layer: layer, isTargeted: isTargeted)
                .id(book.signEdition)
            setting(layer.title, layer.line(of: chop)) {
                if chop.file(of: layer) != nil {
                    Button("Remove") { Task { await book.remove(sign: layer) } }
                        .help("Moves the file to the Trash")
                }
                Button("Choose…") {
                    Task {
                        guard let file = await SpotFolderPick.pick(files: types) else { return }
                        await book.place(file, asSign: layer)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { files, _ in
            guard let file = files.first else { return false }
            Task { await book.place(file, asSign: layer) }
            return true
        } isTargeted: { isTargeted = $0 }
    }

    private var types: [UTType] {
        (layer.takesShapes ? [.svg] : []) + (layer.takesPictures ? [.png, .jpeg, .heic, .tiff] : [])
    }
}
