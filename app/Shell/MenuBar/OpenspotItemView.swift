import OpenspotCore
import SwiftUI

struct OpenspotItemView: View {
    let model: SpotsModel
    let image: NSImage

    private static var leave: Animation { SpotMotion.fade(isShown: false) }
    private static var arrive: Animation { SpotMotion.press }

    var body: some View {
        ZStack {
            Capsule()
                .frame(height: SpotTokens.menuBarPill.height)
                .opacity(model.isMenuBarLit ? SpotTokens.menuBarTint : MotionTokens.hiddenOpacity)
                .animation(SpotMotion.fade(isShown: model.isMenuBarLit), value: model.isMenuBarLit)
            swap.spotShown(!isRunning)
            ZStack {
                Capsule().frame(height: SpotTokens.menuBarPill.height)
                swap.blendMode(.destinationOut)
            }
            .compositingGroup()
            .spotShown(isRunning)
        }
        .animation(SpotMotion.fade(isShown: isRunning), value: isRunning)
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var swap: some View {
        ZStack {
            icon
                .id(face)
                .transition(.asymmetric(
                    insertion: .scale(scale: MotionTokens.menuBarSwapScale).combined(with: .opacity).animation(Self.arrive),
                    removal: .scale(scale: MotionTokens.menuBarSwapScale).combined(with: .opacity).animation(Self.leave)
                ))
        }
    }

    private var count: Int? {
        guard isToasting, model.toasts.count > 1 else { return nil }
        return model.toasts.count
    }

    private var face: String {
        "\(picture.map { String(describing: $0) } ?? "") \(count ?? 0)"
    }

    private var isToasting: Bool {
        !isRunning && model.toasts.isShown
    }

    private var isRunning: Bool {
        model.runningSummary != nil
    }

    private var picture: Icon? {
        model.menuBarIcon(during: model.toasts.leadKind)
    }

    @ViewBuilder
    private var icon: some View {
        HStack(spacing: SpotTokens.menuBarCountGap) {
            if let symbol = picture?.symbol {
                Image(systemName: symbol)
            } else if let picture {
                Rectangle()
                    .frame(width: SpotTokens.menuBarPicture, height: SpotTokens.menuBarPicture)
                    .mask { SpotSharpIcon(picture: picture, size: SpotTokens.menuBarPicture) }
            } else {
                Image(nsImage: image).renderingMode(.template)
            }
            if let count { Text("\(count)").monospacedDigit() }
        }
        .font(SpotType.menuBar)
    }
}
