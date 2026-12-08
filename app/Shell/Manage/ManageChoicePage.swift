import OpenspotCore
import SwiftUI

struct ManageChoicePage: PageView {
    let model: SpotsModel
    @State private var scroll = PageScroll()

    var body: some View {
        let choice = model.manage.choice
        PageForm(scroll: scroll, page: "choice", visit: 0, target: nil) {
            bare {
                Text("\(choice.count) Spots")
                    .font(SpotType.settingsHero)
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
            }
            Section {
                act("Add to Panel", "plus.rectangle.on.rectangle", isOn: choice.adds) { model.addChosenToPanel() }
                act("Remove from Panel", "minus.rectangle", isOn: choice.removes) { model.removeChosenFromPanel() }
                act("Update", "arrow.down.circle", isOn: choice.updates) { model.updateChosen() }
                act("Move to Trash", "trash", isOn: choice.trashes) { model.trashChosen() }
            }
        }
    }

    private func act(_ title: String, _ symbol: String, isOn: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label {
                Text(title)
            } icon: {
                Image(systemName: symbol)
                    .frame(width: SpotTokens.storeMarkerWidth)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!isOn)
    }
}
