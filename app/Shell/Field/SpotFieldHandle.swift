import OpenspotCore
import SwiftUI

struct SpotFieldHandle: View {
    let isOn: Bool
    let isOverGrip: Bool
    @State private var isOver = false

    var body: some View {
        let rect = SpotTokens.fieldHandleRect
        let size = SpotTokens.fieldHandleSize
        dots
            .frame(width: size.width, height: size.height)
            .shadow(color: SpotTheme.guideEdge, radius: SpotTokens.windowGuideShadow)
            .padding(.top, SpotTokens.fieldHandlePad)
            .frame(width: rect.width, height: rect.height, alignment: .top)
            .modifier(SpotShownFade(isShown: isOn && (isOver || isOverGrip)))
            .contentShape(Rectangle())
            .onHover { isOver = $0 }
            .pointerStyle(.grabIdle)
            .modifier(WindowDragGrip(isOn: isOn))
            .allowsHitTesting(isOn)
            .offset(x: rect.minX, y: rect.minY)
    }

    private var dots: some View {
        VStack(spacing: SpotTokens.fieldHandleGap) {
            ForEach(0..<SpotTokens.fieldHandleRows, id: \.self) { _ in
                HStack(spacing: SpotTokens.fieldHandleGap) {
                    ForEach(0..<SpotTokens.fieldHandleColumns, id: \.self) { _ in
                        Circle().fill(SpotTheme.handleDot).frame(width: SpotTokens.fieldHandleDot, height: SpotTokens.fieldHandleDot)
                    }
                }
            }
        }
    }
}
