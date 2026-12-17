import OpenspotCore
import SwiftUI

struct LookPath<Current: View>: View {
    struct Step: Identifiable {
        let title: String
        let go: () -> Void

        var id: String {
            title
        }
    }

    let steps: [Step]
    var font = SpotType.pageHero
    @ViewBuilder let current: () -> Current
    @State private var isOpen = false

    var body: some View {
        HStack(spacing: SpotTokens.pageLookWords) {
            if isOpen {
                ForEach(steps) { step in
                    Button(step.title, action: step.go)
                        .buttonStyle(.borderless)
                        .font(font)
                        .foregroundStyle(.secondary)
                        .help("Go back to \(step.title)")
                    Image(systemName: "chevron.right")
                        .font(font)
                        .imageScale(.small)
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }
                .transition(.opacity)
            } else {
                HStack(spacing: SpotTokens.pageLookPathBarGap) {
                    ForEach(steps.indices, id: \.self) { index in
                        Capsule()
                            .fill(index == steps.count - 1 ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.tertiary))
                            .frame(width: SpotTokens.pageLookPathBar, height: SpotTokens.pageLookPathBarHeight)
                    }
                }
                .transition(.opacity)
                .accessibilityHidden(true)
            }
            current()
                .fixedSize(horizontal: false, vertical: true)
        }
        .contentShape(Rectangle())
        .onHover { isIn in withAnimation(SpotMotion.move) { isOpen = isIn } }
        .accessibilityElement(children: .contain)
        .accessibilityActions {
            ForEach(steps) { step in
                Button("Go back to \(step.title)", action: step.go)
            }
        }
    }
}
