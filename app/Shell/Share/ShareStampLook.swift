import OpenspotCore
import SwiftUI

struct ShareStampLook: View {
    let key: String
    let handle: String
    let short: String
    let chop: Chop
    var mark: String?
    var since: String?
    var isPreview = false
    var label: String?
    @Environment(\.spotSurfaceEdge) private var surface

    var body: some View {
        HStack(spacing: SpotTokens.chopRowGap) {
            ChopTile(key: key, chop: chop, flipsAlone: isPreview, showsMark: false)
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                HStack(alignment: .firstTextBaseline, spacing: SpotTokens.chopMarkGap) {
                    Text(handle).font(SpotType.title).modifier(SpotInk()).lineLimit(1).minimumScaleFactor(SpotType.leastValueScale)
                    if let mark { Text(mark).font(SpotType.detail).foregroundStyle(SpotTheme.glassInk).lineLimit(1) }
                }
                ChopKeyText(short: short)
                if let since { Text(since).font(SpotType.detail).foregroundStyle(SpotTheme.glassInk).lineLimit(1) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(SpotTokens.chopRowInset)
        .frame(maxWidth: .infinity)
        .background(isPreview ? SpotTheme.well : SpotTheme.ink.opacity(SpotTheme.fill), in: SpotRoundShape(surface.inner()))
        .overlay(alignment: .top) {
            if let label {
                Text(label).font(SpotType.detail).foregroundStyle(SpotTheme.onAccent).lineLimit(1)
                    .padding(.horizontal, SpotTokens.chopLabelInsetX).padding(.vertical, SpotTokens.chopLabelInsetY)
                    .background(SpotTheme.accent, in: Capsule())
                    .fixedSize()
                    .frame(height: 0)
            }
        }
        .padding(.top, label == nil ? 0 : SpotTokens.chopLabelRoom)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    static func make(_ values: [String: [String]], _ card: [String: Any], _ send: @escaping (String) -> Void) -> AnyView {
        AnyView(ShareStampLook(
            key: values["account"]?.last ?? "", handle: values["title"]?.last ?? "", short: values["detail"]?.last ?? "",
            chop: Chop(values: values), mark: values["mark"]?.last, since: values["since"]?.last, isPreview: values["preview"]?.last == "true", label: values["label"]?.last
        ))
    }
}
