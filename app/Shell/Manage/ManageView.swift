import OpenspotCore
import SwiftUI

struct ManageView: View {
    let model: SpotsModel
    let origin: CGPoint
    @Environment(\.spotDrawsGlass) private var drawsGlass

    var body: some View {
        let manage = model.manage
        HStack(spacing: 0) {
            ManageSidebar(model: model)
                .frame(width: SpotTokens.manageSidebar)
            Divider()
            VStack(spacing: 0) {
                ManageToolbar(model: model)
                    .frame(height: SpotTokens.manageToolbar)
                Divider()
                HStack(spacing: 0) {
                    ZStack {
                        Group {
                            switch manage.shownLayout {
                            case .icon:
                                ManageGrid(model: model, origin: origin)
                            case .list:
                                ManageList(model: model, origin: origin)
                            case .gallery:
                                ManageGallery(model: model, origin: origin)
                            }
                        }
                        .environment(\.spotDrawsGlass, drawsGlass)
                        .spotShown(manage.opened == nil)
                        .allowsHitTesting(manage.opened == nil)
                        if manage.opened != nil {
                            ManageDetails(model: model, drawsGlass: drawsGlass)
                                .background(SpotTheme.window)
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    if manage.showsInspector {
                        Divider()
                        ManageInspector(model: model, drawsGlass: drawsGlass)
                            .frame(width: SpotTokens.manageInspector)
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
