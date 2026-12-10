import OpenspotCore
import SwiftUI

struct LibraryOverviewPage: PageView {
    let model: SpotsModel
    @State private var scroll = PageScroll()

    var body: some View {
        let overview = model.library.overview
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
                group("Updates") {
                    lines(overview.updates) { item in
                        line(item) { EmptyView() }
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

    private func line(_ item: LibraryListItem, @ViewBuilder _ action: () -> some View) -> some View {
        HStack(spacing: SpotTokens.settingsRowGap) {
            LibraryItemIcon(model: model, item: item, side: SpotTokens.settingsRowTile)
            titled(item.title, item.line)
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            action()
        }
    }
}
