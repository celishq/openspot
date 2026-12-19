import OpenspotCore
import SwiftUI

struct TimelineCard: View {
    let record: TimelineRecord
    let look: TimelineSpotLook?
    let value: String
    var isCompact = false

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.timelineMomentRadius)
        VStack(alignment: .leading, spacing: 0) {
            content
            Divider()
            TimelineCardFoot(record: record, look: look, what: what)
        }
        .frame(minWidth: isCompact ? SpotTokens.timelineFanWidth : SpotTokens.timelineCardMinWidth, maxWidth: isCompact ? SpotTokens.timelineFanWidth : SpotTokens.timelineCardWidth, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .background(SpotTheme.timelinePage)
        .clipShape(shape)
        .overlay { shape.strokeBorder(SpotTheme.timelineCardRim) }
        .shadow(color: SpotTheme.timelineCardShade, radius: SpotTokens.timelineShade, y: SpotTokens.timelineDrop)
    }

    @ViewBuilder
    private var content: some View {
        switch record.kind {
        case .image(let file):
            ZStack {
                SpotTheme.timelineImageGround
                TimelineImage(path: file.path) { image in
                    image.resizable().scaledToFit().padding(SpotTokens.timelineGap)
                } missing: {
                    SpotNativeIcon(path: file.path, size: SpotTokens.timelineFileIcon)
                }
            }
            .frame(maxWidth: .infinity)
            .frame(height: isCompact ? SpotTokens.timelineFanHeight : SpotTokens.timelineTextHeight)
        case .files(let files):
            VStack(alignment: .leading, spacing: SpotTokens.timelineGap) {
                ForEach(files.prefix(SpotTokens.timelineFileLimit), id: \.self) { file in
                    HStack(spacing: SpotTokens.timelineGap) {
                        SpotNativeIcon(path: file.path, size: SpotTokens.timelineFileIcon)
                            .frame(width: SpotTokens.timelineFileIcon, height: SpotTokens.timelineFileIcon)
                        Text(file.lastPathComponent)
                            .font(SpotType.strong)
                            .lineLimit(1)
                            .truncationMode(.middle)
                    }
                }
            }
            .padding(SpotTokens.timelineCardPadding)
        default:
            if value.count > SpotTokens.timelineLongText, !isCompact {
                ScrollView {
                    Text(value)
                        .font(isCode ? SpotType.timelineCodeLong : SpotType.timelineValueLong)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(SpotTokens.timelineCardPadding)
                }
                .frame(maxHeight: SpotTokens.timelineTextHeight)
            } else {
                Text(value)
                    .font(font)
                    .lineLimit(isCompact ? SpotTokens.timelineFanLines : nil)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(SpotTokens.timelineCardPadding)
            }
        }
    }

    private var font: Font {
        if isCode { return value.count > SpotTokens.timelineShortText ? SpotType.timelineCodeLong : SpotType.timelineCode }
        return value.count > SpotTokens.timelineShortText ? SpotType.timelineValueMedium : SpotType.timelineValue
    }

    private var what: String {
        switch record.kind {
        case .image: "Image"
        case .files(let files): files.count == 1 ? "File" : "\(files.count) files"
        default: value.count == 1 ? "1 character" : "\(value.count) characters"
        }
    }

    private var isCode: Bool {
        record.kind == .secret || value.contains("{") || value.contains("func ") || value.hasPrefix("$ ") || value.contains("make ")
    }
}
