import AppKit
import OpenspotCore
import SwiftUI

struct ManageTile: View {
    let model: SpotsModel
    let item: ManageItem
    let isPicked: Bool

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        VStack(alignment: .leading, spacing: 0) {
            ManageItemStage(model: model, item: item)
                .frame(height: SpotTokens.manageStage)
            VStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                HStack(alignment: .firstTextBaseline, spacing: SpotTokens.settingsGroupGap) {
                    Text(item.title)
                        .font(SpotType.strong)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    marks
                        .font(SpotType.settingsCap)
                        .fixedSize()
                }
                Text(item.line)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(SpotTokens.storeTilePadding)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .background(SpotTheme.manageTileFace, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(SpotTheme.ink.opacity(SpotTheme.settingsRim), lineWidth: SpotTokens.settingsRim))
        .overlay(shape.strokeBorder(isPicked ? SpotTheme.settingsSelection : .clear, lineWidth: SpotTokens.manageTileRing))
        .contentShape(shape)
        .onTapGesture { Self.click(item.id, in: model) }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item] rect in
            model.manage.keep(row: item.id, at: rect)
        }
        .onDisappear { [model, item] in model.manage.keep(row: item.id, at: nil) }
        .help(item.note ?? "")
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

    static func scale(of size: SpotSize, in box: CGSize) -> CGFloat {
        let room = 2 * SpotTokens.storeTilePadding
        return min(1, (box.width - room) / SpotTokens.width(columns: size.columns), (box.height - room) / SpotTokens.height(rows: size.rows))
    }

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .store:
            if let mark = item.mark, mark != .get {
                ManageRowMark(mark: mark)
            } else {
                Button { model.getTile(item.id) } label: {
                    Text("Get")
                        .foregroundStyle(SpotTheme.settingsSelection)
                        .padding(.horizontal, SpotTokens.manageRowPadding)
                        .background { Capsule().fill(SpotTheme.ink.opacity(SpotTheme.fill)).padding(.vertical, -SpotTokens.manageRowGap) }
                        .contentShape(Capsule().inset(by: -SpotTokens.manageRowGap))
                }
                .buttonStyle(.plain)
            }
        case .spot:
            HStack(spacing: SpotTokens.manageRowPadding) {
                if item.isOffPanel {
                    Text("Off panel")
                        .foregroundStyle(.secondary)
                }
                if item.isRunning {
                    Circle()
                        .fill(SpotTheme.settingsDone)
                        .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                }
            }
        case .page, .account, .row:
            EmptyView()
        }
    }
}
