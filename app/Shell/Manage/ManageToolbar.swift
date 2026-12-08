import OpenspotCore
import SwiftUI

struct ManageToolbar: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        HStack(spacing: SpotTokens.settingsGroupGap) {
            Text(manage.place.title)
                .font(SpotType.settingsPageTitle)
            Spacer(minLength: 0)
            if let item = manage.pickedItem {
                acts(of: item)
            }
        }
        .padding(.horizontal, SpotTokens.pageMargin)
    }

    @ViewBuilder
    private func acts(of item: ManageItem) -> some View {
        switch item.kind {
        case .page:
            EmptyView()
        case .spot:
            if item.hasUpdate {
                Button("Update") { model.updatePicked() }
            }
            if item.isOffPanel {
                Button("Add to Panel") { model.addPickedToPanel() }
            } else if item.isOnPanel {
                Button("Remove from Panel") { model.removePickedFromPanel() }
            }
        case .store:
            if !item.isInstalled {
                Button("Get") { model.getPicked() }
                    .disabled(model.arrangeStore?.page?.id != item.id)
            }
        }
    }
}
