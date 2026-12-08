import AppKit
import OpenspotCore
import SwiftUI

struct ManageRow: View {
    let model: SpotsModel
    let item: ManageItem
    let place: ManagePlace
    let isPicked: Bool

    var body: some View {
        HStack(spacing: SpotTokens.settingsGroupGap) {
            ManageItemIcon(model: model, item: item, side: SpotTokens.manageListIcon)
            Text(item.title)
                .lineLimit(1)
            Spacer(minLength: 0)
            marks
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

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .page, .account, .row:
            EmptyView()
        case .store:
            if !item.isInstalled {
                Button("Get") { model.getTile(item.id) }
                    .controlSize(.small)
            }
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
            if item.isRunning {
                Circle()
                    .fill(SpotTheme.settingsDone)
                    .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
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
