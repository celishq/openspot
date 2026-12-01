import OpenspotCore
import SwiftUI

struct ChopKeyText: View {
    let short: String
    var ink = SpotTheme.glassInk
    var font = SpotType.detail

    var body: some View {
        words.font(font).monospaced().lineLimit(1)
    }

    private var words: Text {
        let prefix = "npub"
        guard short.hasPrefix(prefix) else { return Text(short).foregroundStyle(ink) }
        return Text("\(Text(prefix).foregroundStyle(ink.opacity(SpotTheme.chopKeyPrefix)))\(Text(short.dropFirst(prefix.count)).foregroundStyle(ink))")
    }
}
