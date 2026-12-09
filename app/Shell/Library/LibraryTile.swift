import AppKit
import OpenspotCore
import SwiftUI

struct LibraryTile: View {
    let model: SpotsModel
    let item: LibraryListItem
    let isPicked: Bool

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        VStack(alignment: .leading, spacing: 0) {
            LibraryItemStage(model: model, item: item)
                .frame(height: SpotTokens.libraryStage)
            VStack(alignment: .leading, spacing: SpotTokens.libraryRowGap) {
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
        .background(SpotTheme.libraryTileFace, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(SpotTheme.ink.opacity(SpotTheme.settingsRim), lineWidth: SpotTokens.settingsRim))
        .overlay(shape.strokeBorder(isPicked ? SpotTheme.settingsSelection : .clear, lineWidth: SpotTokens.libraryTileRing))
        .contentShape(shape)
        .onTapGesture { Self.click(item.id, in: model) }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item] rect in
            model.library.keep(row: item.id, at: rect)
        }
        .onDisappear { [model, item] in model.library.keep(row: item.id, at: nil) }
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
        } else {
            model.pick(id)
        }
    }

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .store:
            if let mark = item.mark, mark != .get {
                LibraryRowMark(mark: mark)
            } else {
                Button { model.get(item.id) } label: {
                    Text("Get")
                        .foregroundStyle(SpotTheme.settingsSelection)
                        .padding(.horizontal, SpotTokens.libraryRowPadding)
                        .background { Capsule().fill(SpotTheme.ink.opacity(SpotTheme.fill)).padding(.vertical, -SpotTokens.libraryRowGap) }
                        .contentShape(Capsule().inset(by: -SpotTokens.libraryRowGap))
                }
                .buttonStyle(.plain)
            }
        case .spot:
            HStack(spacing: SpotTokens.libraryRowPadding) {
                if item.panel == .off {
                    Text("Off panel")
                        .foregroundStyle(.secondary)
                }
                if item.isRunning {
                    Circle()
                        .fill(SpotTheme.settingsDone)
                        .frame(width: SpotTokens.libraryDot, height: SpotTokens.libraryDot)
                }
            }
        case .page, .account, .row:
            EmptyView()
        }
    }
}
