import OpenspotCore
import SwiftUI

struct HubSpotPage: SettingsPageView {
    let model: SpotsModel
    let item: HubListItem
    let standing: SpotStanding
    let wallpaper: CGImage?

    var body: some View {
        HubItemStage(model: model, item: item, wallpaper: wallpaper)
        let use = settings.use
        let isOff = use.map { !book.value(of: $0).isOn } == true
        HubItemTitle(model: model, item: item, use: use)
        if !isOff { banner }
        ForEach(SpotSettings.Part.allCases, id: \.self) { rows(of: $0) }
            .disabled(isOff)
            .opacity(isOff ? SpotTheme.settingsOff : 1)
        HubAbout(model: model, item: item)
    }

    var settings: SpotSettings {
        book.rows.settings(of: standing.id)
    }

    @ViewBuilder
    private func rows(of part: SpotSettings.Part) -> some View {
        switch part {
        case .own: own
        case .notifications: notifications
        case .places: places
        case .search: search
        case .shortcuts: shortcuts
        case .hidden: hidden
        case .permissions: permissions
        }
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
                    if let fix = standing.fix {
                        Button(fix) { act { await $0.fix(standing) } }
                            .buttonStyle(.borderedProminent)
                            .fixedSize()
                    }
                }
            }
        }
    }
}
