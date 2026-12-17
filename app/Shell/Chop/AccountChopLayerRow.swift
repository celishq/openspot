import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct AccountChopLayerRow: PageView {
    let own: OwnChop
    let key: String
    let chop: Chop
    let layer: ChopLayer
    @State private var isTargeted = false

    var body: some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            AccountChopLayerTile(key: key, chop: chop, layer: layer, isTargeted: isTargeted)
            setting(layer.title, layer.line(of: chop)) {
                if chop.files[layer] != nil {
                    Button("Remove") { own.remove(layer) }
                        .help("Moves the file to the Trash")
                }
                Button("Choose…") {
                    Task {
                        guard let file = await SpotFolderPick.pick(files: types) else { return }
                        own.place(file, as: layer)
                    }
                }
            }
        }
        .contentShape(Rectangle())
        .dropDestination(for: URL.self) { files, _ in
            guard let file = files.first else { return false }
            own.place(file, as: layer)
            return true
        } isTargeted: { isTargeted = $0 }
    }

    private var types: [UTType] {
        (layer.takesShapes ? [.svg] : []) + (layer.takesPictures ? [.png, .jpeg, .heic, .tiff] : [])
    }
}
