import OpenspotCore
import SwiftUI

struct SpotArrangeHeader: View {
    let model: SpotsModel

    var body: some View {
        let rect = SpotFieldView.rect
        let columns = model.panel.columns
        let isFull = model.arranging == .full
        HStack {
            ZStack(alignment: .leading) {
                Text("Arranging spots")
                    .opacity(isFull ? 1 : MotionTokens.hiddenOpacity)
                Text("Arrange spots")
                    .opacity(isFull ? MotionTokens.hiddenOpacity : 1)
            }
            .font(SpotType.input)
            .foregroundStyle(SpotTheme.ink)
            Spacer()
            Picker("Columns", selection: Binding(get: { columns }, set: { model.set(columns: $0) })) {
                ForEach(OpenspotCore.PanelLayout.widths, id: \.self) { Text("\($0)").tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            ZStack {
                SpotRoundButton(icon: .symbol("checkmark"), label: "Done", look: .strong) { model.endArranging() }
                    .opacity(isFull ? 1 : MotionTokens.hiddenOpacity)
                    .allowsHitTesting(isFull)
                    .accessibilityHidden(!isFull)
                SpotRoundButton(icon: .symbol("arrow.up.left.and.arrow.down.right"), label: "Arrange", look: .strong) { model.arrange() }
                    .help("Arrange")
                    .opacity(isFull ? MotionTokens.hiddenOpacity : 1)
                    .allowsHitTesting(!isFull)
                    .accessibilityHidden(isFull)
            }
        }
        .padding(.leading, SpotTokens.padding + SpotTokens.glyphInset)
        .padding(.trailing, SpotTokens.padding)
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
        .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
    }
}
