import OpenspotCore
import SwiftUI

struct SharedFileLook: View {
    @Environment(\.spotSurfaceEdge) private var surface
    @State private var isDragging = false
    let name: String
    let detail: String?
    let path: String
    let glyph: String
    var isWorking = false

    var body: some View {
        VStack(spacing: SpotTokens.sharedFileGap) {
            ZStack {
                Image(systemName: "doc.fill").font(SpotType.sharedDocument).foregroundStyle(SpotTheme.sharedPaper)
                Image(systemName: glyph).font(SpotType.sharedGlyph).foregroundStyle(SpotTheme.sharedGlyph).offset(y: SpotTokens.sharedGlyphDrop)
            }
            .compositingGroup()
            .opacity(isWorking ? SpotTheme.sharedWorking : 1)
            Text(name).font(SpotType.title).modifier(SpotInk()).lineLimit(1)
            if isWorking {
                ProgressView().progressViewStyle(.linear).frame(width: SpotTokens.sharedProgressWidth).padding(.top, SpotTokens.sharedFileGap)
            } else if let detail {
                Text(detail).font(SpotType.detail).modifier(SpotSecondaryText()).lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: SpotTokens.sharedWellHeight)
        .background(SpotTheme.well, in: SpotRoundShape(surface.inner()))
        .frame(maxHeight: .infinity, alignment: .top)
        .contentShape(Rectangle())
        .pointerStyle(isWorking ? .default : .grabIdle)
        .gesture(DragGesture(minimumDistance: 4).onChanged { _ in
            guard !isDragging, !isWorking else { return }
            isDragging = SpotFileDrag.begin([path], onDrop: {}, onEnd: { isDragging = false })
        })
        .help(isWorking ? "Openspot is building \(name)" : "Drag \(name) into a message")
    }

    static func make(_ values: [String: [String]], _ card: [String: Any], _ send: @escaping (String) -> Void) -> AnyView {
        AnyView(SharedFileLook(
            name: values["title"]?.last ?? "", detail: values["detail"]?.last, path: values["path"]?.last ?? "", glyph: values["icon"]?.last ?? "app",
            isWorking: values["working"]?.last == "true"
        ))
    }
}
