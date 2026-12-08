import OpenspotCore
import SwiftUI

struct ManageFilter: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        HStack(spacing: 0) {
            ForEach(manage.places, id: \.self) { place in
                button(place, isOn: place == manage.place)
            }
        }
        .padding(SpotTokens.manageRowGap)
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SpotTokens.manageRowPadding)
        .padding(.vertical, SpotTokens.manageRowPadding)
    }

    private func button(_ place: ManagePlace, isOn: Bool) -> some View {
        let count = place.isAlert ? model.manage.items(of: place).count : 0
        return Button { model.open(place: place) } label: {
            Label(place.title, systemImage: place.symbol)
                .labelStyle(.iconOnly)
                .symbolVariant(isOn ? .fill : .none)
                .foregroundStyle(isOn ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                .frame(width: SpotTokens.manageFilterIcon, height: SpotTokens.manageFilterIcon)
                .overlay(alignment: .topTrailing) {
                    if count > 0 { badge(count) }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(place.title)
        .accessibilityLabel(place.title)
    }

    private func badge(_ count: Int) -> some View {
        Text("\(count)")
            .font(SpotType.manageFilterBadge)
            .foregroundStyle(SpotTheme.settingsBadgeInk)
            .padding(.horizontal, SpotTokens.manageRowGap)
            .frame(minWidth: SpotTokens.manageFilterBadge, minHeight: SpotTokens.manageFilterBadge)
            .background(SpotTheme.settingsBadge, in: Capsule())
    }
}
