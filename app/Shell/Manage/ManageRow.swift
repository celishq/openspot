import AppKit
import OpenspotCore
import SwiftUI

struct ManageRow: View {
    let model: SpotsModel
    let item: ManageItem
    let place: ManagePlace
    let isPicked: Bool
    let columns: Int

    var body: some View {
        HStack(spacing: SpotTokens.settingsGroupGap) {
            ManageItemIcon(model: model, item: item, side: SpotTokens.manageListIcon)
            Text(item.title)
                .lineLimit(1)
            marks
            Spacer(minLength: 0)
            if columns > 0 { column(item.location.title, width: SpotTokens.manageLocationColumn) }
            if columns > 1 { column(item.size.map { $0.name.capitalized } ?? "", width: SpotTokens.manageShortColumn) }
            if columns > 2 { column(item.isYours ? (item.isOnPanel ? "Yes" : "No") : "", width: SpotTokens.manageShortColumn) }
            if columns > 3 {
                Circle()
                    .fill(item.isRunning ? SpotTheme.settingsDone : .clear)
                    .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                    .frame(width: SpotTokens.manageShortColumn, alignment: .leading)
            }
        }
        .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.primary))
        .padding(.horizontal, SpotTokens.manageRowPadding)
        .padding(.vertical, SpotTokens.manageListRowPadding)
        .background(isPicked ? SpotTheme.settingsSelection : .clear, in: SpotRoundShape(radius: SpotTokens.manageRowRadius))
        .contentShape(Rectangle())
        .onTapGesture { Self.click(item.id, in: model) }
        .modifier(ManageItemDrag(model: model, id: item.id))
        .modifier(SpotPointerMove(at: { [model, item] in model.pointRow(item.id, isIn: $0 != nil) }))
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item] rect in
            model.manage.keep(row: item.id, at: rect)
        }
        .onDisappear { [model, item] in model.manage.keep(row: item.id, at: nil) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
    }

    static func click(_ id: String, in model: SpotsModel) {
        let flags = NSEvent.modifierFlags
        if flags.contains(.command) {
            model.togglePick(id)
        } else if flags.contains(.shift) {
            model.extendPick(to: id)
        } else if (NSApp.currentEvent?.clickCount ?? 1) > 1 {
            model.openItem(id)
        } else {
            model.pick(id)
        }
    }

    private func column(_ words: String, width: CGFloat) -> some View {
        Text(words)
            .font(SpotType.settingsLine)
            .foregroundStyle(isPicked ? AnyShapeStyle(SpotTheme.onAccent) : AnyShapeStyle(.secondary))
            .lineLimit(1)
            .frame(width: width, alignment: .leading)
    }

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .page, .account, .row:
            EmptyView()
        case .store:
            pill(item.isInstalled ? "Installed" : "Get")
        case .spot:
            if place == .updates {
                pill("Update")
            } else if place == .needsYou, let fix = item.fix {
                Button(fix) { model.fix(item.id) }
                    .controlSize(.small)
            } else if item.needsYou {
                Text("!")
                    .font(SpotType.settingsBadge)
                    .foregroundStyle(SpotTheme.settingsBadgeInk)
                    .frame(width: SpotTokens.settingsBadge, height: SpotTokens.settingsBadge)
                    .background(SpotTheme.settingsBadge, in: Circle())
            }
        }
    }

    private func pill(_ words: String) -> some View {
        Text(words)
            .font(SpotType.settingsCap)
            .padding(.horizontal, SpotTokens.manageRowPadding)
            .padding(.vertical, SpotTokens.manageRowGap)
            .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
    }
}
