import OpenspotCore
import SwiftUI

struct HubSpotPage: SettingsPageView {
    let model: SpotsModel
    let item: HubListItem
    let standing: SpotStanding
    let wallpaper: CGImage?

    var body: some View {
        HubItemStage(model: model, item: item, wallpaper: wallpaper)
        HubItemTitle(model: model, item: item)
        banner
        settings
        openIt
        actions
        hidden
        permissions
        HubAbout(model: model, item: item)
    }

    @ViewBuilder
    private var banner: some View {
        if let banner = standing.banner {
            Section {
                HStack(spacing: SpotTokens.pageRowGap) {
                    Circle()
                        .fill(SpotTheme.settingsState(standing.readiness))
                        .frame(width: SpotTokens.pageDot, height: SpotTokens.pageDot)
                        .frame(width: SpotTokens.pageRowTile)
                    titled(banner.title, banner.line)
                    Spacer(minLength: SpotTokens.pageTrailingGap)
                }
            }
        }
    }

    private var settings: some View {
        ForEach(book.rows.ownGroups(of: standing.id), id: \.[0].item) { rows in
            if rows[0].kind == .items {
                group(rows[0].title) { SettingItemsView(model: model, row: rows[0], items: book.settingItems[rows[0].item]) }
            } else {
                group(SettingRows.ownGroup) { lines(rows) { settingLine($0) } }
            }
        }
    }

    @ViewBuilder
    private var hidden: some View {
        let rows = model.hiddenSources.first { $0.id == standing.id }?.hidden ?? []
        if !rows.isEmpty {
            group("Hidden from Search") {
                ForEach(rows) { hiddenLine($0, "") }
            }
        }
    }

    @ViewBuilder
    private var permissions: some View {
        if !standing.accesses.isEmpty {
            group("Permissions") {
                lines(standing.accesses.compactMap(book.access.access)) { accessLine($0) }
            }
        }
    }
}
