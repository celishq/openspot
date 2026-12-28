import OpenspotCore
import SwiftUI

struct SpotFloatView: View {
    let model: SpotsModel
    let id: String
    var isHung = false
    let onSize: (CGSize) -> Void

    @State private var dropTarget: String?
    @State private var dropWords: String?

    var body: some View {
        let entry = model.card(id: id)
        let run = model.runsByID[id]
        let size = size(entry, run)
        Group {
            if let entry, let run {
                if entry.kind.opensSheet {
                    sheet(entry, run, size: size)
                } else {
                    card(entry)
                }
            }
        }
        .onDrop(of: [.fileURL], delegate: SpotFloatDrop(id: id, place: .float, model: model, target: $dropTarget))
        .onChange(of: dropTarget) { dropWords = dropTarget.flatMap { model.dropWords(SpotPanelDrop.paths, on: $0) } }
        .onChange(of: size, initial: true) { onSize(size) }
        .environment(\.spotIsShown, true)
        .environment(\.spotViewPlace, SpotViewPlace(model: model, place: .float(id)))
        .environment(\.spotViewDates, entry?.spot.viewDates ?? [:])
        .id(SpotLoadedTheme.shared.layout)
    }

    private func size(_ entry: SpotsModel.Entry?, _ run: SpotRun?) -> CGSize {
        guard let entry, let run else { return CGSize(width: SpotTokens.panelWidth, height: SpotTokens.cell) }
        guard entry.kind.opensSheet else {
            return CGSize(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
        }
        return model.floatLook(of: id)?.window ?? SpotTokens.sheetRect(run.lines, parts: run.panel, top: .bare).size
    }

    @ViewBuilder
    private func sheet(_ entry: SpotsModel.Entry, _ run: SpotRun, size: CGSize) -> some View {
        if let look = model.floatLook(of: id) {
            GeometryReader { window in
                HStack(spacing: 0) {
                    let width = look.showsPeek ? (window.size.width / 2).rounded() : window.size.width
                    let isRoomy = window.size.height > SpotTokens.sheetRowsTop
                    VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
                        header(entry, run)
                        if isRoomy {
                            SpotSheetBody(panel: run.panel, host: FloatHost(model: model, run: run), size: CGSize(width: width - 2 * SpotTokens.padding, height: window.size.height - 2 * SpotTokens.padding - SpotTokens.glyph - SpotTokens.rowGap))
                        }
                    }
                    .padding(SpotTokens.padding)
                    .frame(width: width, height: window.size.height, alignment: .topLeading)
                    if look.showsPeek, let peek = model.floatPeek(of: id) {
                        FloatPeek(peek: peek)
                            .frame(width: window.size.width - width, height: window.size.height)
                    }
                }
            }
            .environment(\.spotNode.variants, isHung ? [.sheet, .menubarSheet] : [.sheet])
            .modifier(FloatSurface(dropWords: dropWords))
        } else {
            still(entry, run, size: size)
        }
    }

    private func still(_ entry: SpotsModel.Entry, _ run: SpotRun, size: CGSize) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
            header(entry, run)
            SpotSheetBody(panel: run.panel, host: FloatHost(model: model, run: run))
        }
        .padding(SpotTokens.padding)
        .environment(\.spotNode.variants, isHung ? [.sheet, .menubarSheet] : [.sheet])
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .modifier(FloatSurface(dropWords: dropWords))
    }

    private func header(_ entry: SpotsModel.Entry, _ run: SpotRun) -> some View {
        HStack(spacing: SpotTokens.wordsGap) {
            SpotGlyph(entry: entry)
                .modifier(SpotFileDragSource(items: run.list.shown, hasFiles: run.list.hasFiles, onDrop: { model.dragOut($0, of: id) }))
            SpotSheetTitle(title: run.shownState.title, subtitle: run.shownState.subtitle)
            Spacer(minLength: 0)
            if model.floatPeek(of: id) != nil {
                let words = model.floatLook(of: id)?.showsPeek == true ? "Close Peek" : "Peek"
                SpotRoundButton(icon: .symbol("sidebar.right"), label: words) { model.toggleFloatPeek(id) }
                    .help("⌘P")
            }
            if !isHung { SpotRoundButton(icon: .symbol("xmark"), label: "Close") { model.land(id) } }
        }
    }

    private func card(_ entry: SpotsModel.Entry) -> some View {
        SpotCardView(
            entry: entry,
            size: entry.size,
            index: -1,
            isPressed: false,
            takesDrag: dropTarget != nil,
            isDropTarget: dropTarget != nil,
            model: model,
            place: .float(id),
            onTap: { model.pressFloatCard(id) }
        )
    }
}

private struct FloatSurface: ViewModifier {
    let dropWords: String?

    func body(content: Content) -> some View {
        let shape = SpotRoundShape(.sheet)
        content
            .modifier(SpotGlass(shape: shape))
            .overlay { FloatDropWords(words: dropWords, shape: shape) }
    }
}

private struct FloatDropWords<Edge: Shape>: View {
    let words: String?
    let shape: Edge

    var body: some View {
        if let words {
            Text(words)
                .font(SpotType.body)
                .foregroundStyle(SpotTheme.onSolid)
                .lineLimit(1)
                .padding(.horizontal, SpotTokens.padding)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(SpotTheme.accent, in: shape)
                .allowsHitTesting(false)
        }
    }
}
