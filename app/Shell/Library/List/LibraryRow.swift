import OpenspotCore
import SwiftUI

struct LibraryRow: View {
    let model: SpotsModel
    let item: LibraryListItem

    var body: some View {
        HStack(spacing: 0) {
            Label {
                Text(item.title)
                    .lineLimit(1)
            } icon: {
                LibraryItemIcon(model: model, item: item, side: SpotTokens.libraryListIcon)
                    .modifier(LibraryLiftedSlot(library: model.library, id: item.id, shape: SpotRoundShape(radius: SpotTokens.libraryListIcon * SpotTokens.settingsTileCorner)))
            }
            Spacer(minLength: SpotTokens.libraryRowPadding)
            if let mark = item.mark {
                LibraryRowMark(mark: mark)
                    .fixedSize()
            }
        }
        .frame(height: SpotTokens.libraryListRow)
        .modifier(LibraryItemDrag(model: model, id: item.id))
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item] rect in
            model.library.keep(row: item.id, at: rect)
        }
        .onDisappear { [model, item] in model.library.keep(row: item.id, at: nil) }
        .help(item.note ?? "")
        .accessibilityLabel(item.title)
    }
}
