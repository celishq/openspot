import OpenspotCore
import SwiftUI

struct ManageOverviewPage: PageView {
    let model: SpotsModel
    @State private var scroll = PageScroll()

    var body: some View {
        let overview = model.manage.overview
        PageForm(scroll: scroll, page: "overview", visit: 0, target: nil) {
            if overview.isEmpty {
                bare {
                    Text("Nothing waits for you")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                }
            }
            if !overview.needsYou.isEmpty {
                group("Needs You") {
                    lines(overview.needsYou) { item in
                        line(item) {
                            Button(item.fix ?? "Allow…") { model.fix(item.id) }
                        }
                    }
                }
            }
            if !overview.updates.isEmpty {
                Section {
                    lines(overview.updates) { item in
                        line(item) { EmptyView() }
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Updates")
                            .font(SpotType.settingsGroup)
                            .foregroundStyle(.primary)
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        Button("Update All") { model.updateAll() }
                            .buttonStyle(.link)
                            .foregroundStyle(SpotTheme.accent)
                    }
                }
            }
            if !overview.picks.isEmpty {
                Section {
                    lines(overview.picks) { item in
                        line(item) {
                            Button("Get") { model.openStorePage(item.id) }
                                .buttonBorderShape(.capsule)
                        }
                    }
                } header: {
                    HStack(alignment: .firstTextBaseline) {
                        Text("From the Store")
                            .font(SpotType.settingsGroup)
                            .foregroundStyle(.primary)
                        Spacer(minLength: SpotTokens.settingsValueGap)
                        Button("See All") { model.show(tab: .store) }
                            .buttonStyle(.link)
                            .foregroundStyle(SpotTheme.accent)
                    }
                }
            }
        }
    }

    private func line(_ item: ManageItem, @ViewBuilder _ action: () -> some View) -> some View {
        HStack(spacing: SpotTokens.settingsRowGap) {
            ManageItemIcon(model: model, item: item, side: SpotTokens.settingsRowTile)
            titled(item.title, item.line)
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            action()
        }
    }
}
