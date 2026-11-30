import OpenspotCore
import SwiftUI

struct ShareStampLook: View {
    let key: String
    let handle: String
    let short: String
    let chop: Chop
    var isPreview = false
    @Environment(\.spotSurfaceEdge) private var surface

    var body: some View {
        HStack(spacing: SpotTokens.chopRowGap) {
            ChopTile(key: key, chop: chop, flipsAlone: isPreview)
            VStack(alignment: .leading, spacing: SpotTokens.chopLineGap) {
                Text(handle).font(SpotType.title).modifier(SpotInk()).lineLimit(1).minimumScaleFactor(SpotType.leastValueScale)
                shortKey.font(SpotType.detail).monospaced().lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, SpotTokens.chopRowInset)
        .padding(.horizontal, isPreview ? SpotTokens.chopRowInset : SpotTokens.chopBareInset)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(isPreview ? SpotTheme.well : .clear, in: SpotRoundShape(surface.inner()))
    }

    private var shortKey: Text {
        let prefix = "npub"
        guard short.hasPrefix(prefix) else { return Text(short).foregroundStyle(SpotTheme.glassInk) }
        return Text(prefix).foregroundStyle(SpotTheme.glassInk.opacity(SpotTheme.chopKeyPrefix)) + Text(short.dropFirst(prefix.count)).foregroundStyle(SpotTheme.glassInk)
    }

    static func make(_ values: [String: [String]], _ card: [String: Any], _ send: @escaping (String) -> Void) -> AnyView {
        AnyView(ShareStampLook(
            key: values["npub"]?.last ?? "", handle: values["title"]?.last ?? "", short: values["detail"]?.last ?? "",
            chop: Chop(values: values), isPreview: values["preview"]?.last == "true"
        ))
    }
}
