import OpenspotCore
import SwiftUI

struct ShareStepLook: View {
    let symbol: String
    let title: String
    let detail: String?

    var body: some View {
        HStack(alignment: .top, spacing: SpotTokens.padding - SpotTokens.stepTextPull) {
            Image(systemName: symbol)
                .font(SpotType.glyph)
                .foregroundStyle(SpotTheme.ink)
                .frame(width: SpotTokens.glyph, height: SpotTokens.glyph)
                .background(SpotTheme.ink.opacity(SpotTheme.track), in: Circle())
            VStack(alignment: .leading, spacing: SpotType.lineGap) {
                Text(title).font(SpotType.title).foregroundStyle(SpotTheme.ink).lineLimit(1)
                if let detail {
                    Text(detail).font(SpotType.detail).modifier(SpotSecondaryText()).lineLimit(SpotTokens.stepDetailLines)
                }
            }
            .padding(.top, SpotTokens.stepTextDrop)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    static func make(_ values: [String: [String]], _ card: [String: Any], _ send: @escaping (String) -> Void) -> AnyView {
        AnyView(ShareStepLook(
            symbol: values["icon"]?.last ?? "circle", title: values["title"]?.last ?? "", detail: values["detail"]?.last
        ))
    }
}
