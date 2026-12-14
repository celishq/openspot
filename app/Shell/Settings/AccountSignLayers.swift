import OpenspotCore
import SwiftUI
import UniformTypeIdentifiers

struct AccountSignLayers: PageView {
    let book: SettingsBook
    let key: String
    let chop: Chop

    var body: some View {
        ForEach(ChopLayer.allCases, id: \.self) { layer in
            HStack(spacing: SpotTokens.pageValueGap) {
                AccountSignLayerTile(book: book, key: key, chop: chop, layer: layer)
                    .id(book.signEdition)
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
                }
            }
        }

        private static func types(of layer: ChopLayer) -> [UTType] {
            (layer.takesShapes ? [.svg] : []) + (layer.takesPictures ? [.png, .jpeg, .heic, .tiff] : [])
        }
    }
