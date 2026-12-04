import OpenspotCore
import SwiftUI

struct SpotArrangeHeader: View {
    let model: SpotsModel

    var body: some View {
        let rect = SpotFieldView.rect
        let columns = model.panel.columns
        HStack {
            Text(model.arranging == .full ? "Arranging spots" : "Arrange spots")
                .font(SpotType.input)
                .foregroundStyle(SpotTheme.ink)
            Spacer()
            Picker("Columns", selection: Binding(get: { columns }, set: { model.set(columns: $0) })) {
                ForEach(OpenspotCore.PanelLayout.widths, id: \.self) { Text("\($0)").tag($0) }
            }
            .spotPickerStyle(segmented: true)
            .labelsHidden()
            .fixedSize()
            if model.arranging == .full {
                SpotRoundButton(icon: .symbol("checkmark"), label: "Done", look: .strong) { model.endArranging() }
            } else {
                SpotRoundButton(icon: .symbol("arrow.up.left.and.arrow.down.right"), label: "Arrange", look: .strong) { model.arrange() }
                    .help("Arrange")
            }
        }
        .padding(.leading, SpotTokens.padding + SpotTokens.glyphInset)
        .padding(.trailing, SpotTokens.padding)
        .frame(width: rect.width, height: rect.height)
        .offset(x: rect.minX, y: rect.minY)
        .frame(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
    }
}
