import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct AccountSignLayers: PageView {
    let book: SettingsBook
    let chop: Chop

    var body: some View {
        ForEach(ChopLayer.allCases, id: \.self) { layer in
            setting(layer.title, layer.line(of: chop)) {
                if chop.file(of: layer) != nil {
                    Button("Remove") { Task { await book.remove(sign: layer) } }
                        .help("Moves the file to the Trash")
                }
                Button("Choose…") {
                    Task {
                        guard let file = await SpotFolderPick.pick(files: Self.types(of: layer)) else { return }
                        await book.place(file, asSign: layer)
                    }
                }
            }
            .contentShape(Rectangle())
            .dropDestination(for: URL.self) { files, _ in
                guard let file = files.first else { return false }
                Task { await book.place(file, asSign: layer) }
                return true
            }
        }
    }

    private static func types(of layer: ChopLayer) -> [UTType] {
        (layer.takesShapes ? [.svg] : []) + (layer.takesPictures ? [.png, .jpeg, .heic, .tiff] : [])
    }
}
