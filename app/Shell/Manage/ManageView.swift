import OpenspotCore
import SwiftUI

struct ManageView: View {
    let model: SpotsModel
    let origin: CGPoint
    @Environment(\.spotDrawsGlass) private var drawsGlass

    var body: some View {
        HStack(spacing: 0) {
            ManageSidebar(model: model)
                .frame(width: SpotTokens.manageSidebar)
            Divider()
            VStack(spacing: 0) {
                ManageToolbar(model: model)
                    .frame(height: SpotTokens.manageToolbar)
                Divider()
                if model.manage.isGrid {
                    ZStack {
                        ManageGrid(model: model, origin: origin)
                            .environment(\.spotDrawsGlass, drawsGlass)
                            .spotShown(model.manage.opened == nil)
                            .allowsHitTesting(model.manage.opened == nil)
                        if model.manage.opened != nil {
                            ManageDetails(model: model, drawsGlass: drawsGlass)
                                .background(SpotTheme.window)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    HStack(spacing: 0) {
                        if model.manage.place != .account {
                            ManageList(model: model, origin: origin)
                                .frame(width: SpotTokens.manageList)
                            Divider()
                        }
                        ManageDetails(model: model, drawsGlass: drawsGlass)
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                }
            }
        }
        .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.manageRadius))
        .clipShape(SpotRoundShape(radius: SpotTokens.manageRadius))
        .overlay { ManageMenuCatch(model: model) }
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, origin] rect in
            model.manage.keep(bounds: rect.offsetBy(dx: -origin.x, dy: -origin.y))
        }
        .environment(\.spotDrawsGlass, false)
    }
}

private struct ManageMenuCatch: View {
    let model: SpotsModel

    var body: some View {
        if model.isMenuOpen {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { model.leaveMenu() }
        }
    }
}
