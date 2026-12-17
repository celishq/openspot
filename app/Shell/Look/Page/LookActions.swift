import OpenspotCore
import SwiftUI

struct LookActions: View {
    let model: SpotsModel

    var body: some View {
        if model.lookCard == nil, model.settingsBook.lookEdit != nil {
            Menu {
                Button(role: .destructive) { Self.trash(model: model) } label: {
                    Label { Text("Delete look").foregroundStyle(SpotTheme.settingsRemove) } icon: { SpotMenuSymbol.tinted("trash", SpotTheme.settingsRemove) }
                }
            } label: {
                SpotMenuSymbol.upright("ellipsis", side: SpotTokens.lookMoreSide)
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.borderless)
            .fixedSize()
            .background(Color.primary.opacity(SpotTheme.settingsStepFill), in: Circle())
            .contentShape(Circle())
            .help("More for this look")
            .accessibilityLabel("More for this look")
        }
    }

    static func leave(model: SpotsModel) {
        let book = model.settingsBook
        let isTouched = model.lookStudio.shelf.isChanged
        Task {
            await model.lookStudio.close()
            model.endLookPick()
            await book.leaveLook(isTouched: isTouched)
        }
    }

    static func trash(model: SpotsModel) {
        let book = model.settingsBook
        Task { await book.trashLook() }
    }
}
