import OpenspotCore
import SwiftUI

struct LookRail: View {
    let tabs: [LookTab]
    @Binding var chosen: LookTab

    var body: some View {
        ViewThatFits(in: .horizontal) {
            rail
            picker
        }
    }

    private var picker: some View {
        Picker("Section", selection: $chosen) {
            ForEach(tabs) { item in
                Label(item.title, systemImage: item.symbol)
                    .tag(item)
            }
        }
        .pickerStyle(.menu)
        .labelsHidden()
        .controlSize(.large)
        .fixedSize()
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var rail: some View {
        HStack(spacing: 0) {
            ForEach(tabs) { item in
                let isChosen = item == chosen
                Label(item.title, systemImage: item.symbol)
                    .labelStyle(.titleAndIcon)
                    .font(SpotType.pageLead)
                    .lineLimit(1)
                    .fixedSize()
                    .foregroundStyle(isChosen ? AnyShapeStyle(SpotTheme.settingsKeyInk) : AnyShapeStyle(.primary))
                    .padding(.horizontal, SpotTokens.pageLookBlockInset)
                    .frame(maxWidth: .infinity)
                    .frame(height: SpotTokens.pageLookRailItem - SpotTokens.pageLookRing * 2)
                    .background(isChosen ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.clear), in: Capsule())
                    .contentShape(Capsule())
                    .onTapGesture { chosen = item }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(item.title)
                    .accessibilityAddTraits(isChosen ? [.isButton, .isSelected] : .isButton)
                    .accessibilityAction(.default) { chosen = item }
            }
        }
        .padding(SpotTokens.pageLookRing)
        .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: Capsule())
    }
}
