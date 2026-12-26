import OpenspotCore
import SwiftUI

struct HubItemTitle: PageView {
    let model: SpotsModel
    let item: HubListItem
    var use: SettingRow?

    @ViewBuilder
    var body: some View {
        if item.own == nil {
            bare { content }
        } else {
            Section { content }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: SpotTokens.hubHeroGap) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: SpotTokens.hubHeroGap) {
                    words
                    Spacer(minLength: 0)
                    button
                    useSwitch
                }
                VStack(alignment: .leading, spacing: SpotTokens.pageHeroGap) {
                    words
                    HStack(spacing: SpotTokens.hubHeroGap) {
                        button
                        useSwitch
                    }
                }
            }
            if let note = item.note {
                Text(note)
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    @ViewBuilder
    private var useSwitch: some View {
        if let use {
            let book = model.settingsBook
            switchToggle(use.title, isOn: Binding(get: { book.value(of: use).isOn }, set: { isOn in Task { await book.set(use, on: isOn) } }))
                .controlSize(.regular)
                .settingsTarget(use.item, of: book)
        }
    }

    private var words: some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            HubItemIcon(model: model, icon: item.icon, side: SpotTokens.pageCompactTile)
            VStack(alignment: .leading, spacing: SpotTokens.pageTitleGap) {
                Text(item.title)
                    .font(SpotType.pageHero)
                    .foregroundStyle(.primary)
                if !item.line.isEmpty {
                    Text(item.line)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .fixedSize()
        .textCase(nil)
    }

    @ViewBuilder
    private var button: some View {
        if let action = item.offer, !(item.own != nil && action.isAllow) {
            if action == .openInSpots {
                Button(action.title) { model.takeOffer() }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .fixedSize()
            } else if case .judged = action {
                Button(action.title) {}
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(true)
                    .fixedSize()
            } else {
                let isRunning = item.act != nil && item.act != .judging(.rejected)
                HStack(spacing: SpotTokens.hubHeroGap) {
                    if item.store?.proposal != nil {
                        HubRejectButton(model: model, item: item)
                    }
                    Button { model.takeOffer() } label: {
                        HubOfferLabel(title: action.title, isRunning: isRunning)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(item.act != nil)
                    .accessibilityLabel(isRunning ? item.act?.title ?? action.title : action.title)
                    .fixedSize()
                }
            }
        }
    }
}
