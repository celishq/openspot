import OpenspotCore
import SwiftUI

struct SettingsPictureChoice: View {
    let row: SettingRow
    @Binding var chosen: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            grid(columns: row.choices.count)
            grid(columns: 2)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(row.title)
    }

    private func grid(columns: Int) -> some View {
        Grid(horizontalSpacing: SpotTokens.pagePictureGap, verticalSpacing: SpotTokens.pagePictureGap) {
            ForEach(Array(stride(from: 0, to: row.choices.count, by: max(columns, 1))), id: \.self) { start in
                GridRow {
                    ForEach(row.choices[start..<min(start + columns, row.choices.count)], id: \.self) { tile($0) }
                }
            }
        }
    }

    private func tile(_ choice: String) -> some View {
        let isChosen = chosen == choice
        let shape = SpotRoundShape(radius: SpotTokens.pagePictureCorner)
        return Button { chosen = choice } label: {
            VStack(spacing: SpotTokens.pagePictureName) {
                Text(choice)
                    .font(SpotType.pageLine)
                    .foregroundStyle(isChosen ? Color.accentColor : Color.primary)
                ZStack {
                    if let url = row.picture(of: choice) {
                        SettingsPicture(url: url, side: SpotTokens.pagePictureHeight, fit: .fill)
                    }
                }
                .frame(width: SpotTokens.pagePictureWidth, height: SpotTokens.pagePictureHeight)
                .background(Color.primary.opacity(SpotTheme.settingsQuietFill))
                .clipShape(shape)
                .padding(SpotTokens.pagePictureRingGap)
                .overlay {
                    if isChosen {
                        SpotRoundShape(radius: SpotTokens.pagePictureCorner + SpotTokens.pagePictureRingGap)
                            .strokeBorder(Color.accentColor, lineWidth: SpotTokens.pageLookRing)
                    }
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(choice)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
