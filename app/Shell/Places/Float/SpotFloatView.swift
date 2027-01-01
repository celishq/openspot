import OpenspotCore
import SwiftUI

struct SpotFloatView: View {
    let model: SpotsModel
    let id: String
    let kind: FloatKind
    var onMenu: (CGRect?) -> Void = { _ in }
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
                    sheet(entry, run)
                } else {
                    card(entry)
                }
            }
        }
        .overlayPreferenceValue(SpotMenuAnchor.self) { FloatMenuPlace(model: model, id: id, item: $0, onMenu: onMenu) }
        .onDrop(of: [.fileURL], delegate: SpotFloatDrop(id: id, place: .float, model: model, target: $dropTarget))
        .onChange(of: dropTarget) { dropWords = dropTarget.flatMap { model.dropWords(SpotPanelDrop.paths, on: $0) } }
        .onChange(of: size, initial: true) { onSize(size) }
        .onChange(of: model.isPinned(float: id)) { onSize(size) }
        .environment(\.spotIsShown, true)
        .environment(\.spotViewPlace, SpotViewPlace(model: model, place: .float(id)))
        .environment(\.spotViewDates, entry?.spot.viewDates ?? [:])
        .id(SpotLoadedTheme.shared.layout)
    }

    private func size(_ entry: SpotsModel.Entry?, _ run: SpotRun?) -> CGSize {
        guard let entry, run != nil else { return CGSize(width: SpotTokens.panelWidth, height: SpotTokens.cell) }
        guard entry.kind.opensSheet else {
            return CGSize(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
        }
        return model.floatWindow(of: id)
    }

    @ViewBuilder
    private func sheet(_ entry: SpotsModel.Entry, _ run: SpotRun) -> some View {
        if kind == .window {
            page(run)
                .environment(\.spotSurfaceEdge, .sheet)
                .overlay { FloatDropWords(words: dropWords, shape: Rectangle()) }
                .navigationTitle(run.shownState.title)
                .navigationSubtitle(run.shownState.subtitle ?? "")
                .toolbar { FloatToolbar(model: model, entry: entry, run: run) }
        } else {
            page(run) { header(entry, run) }
                .modifier(FloatSurface(dropWords: dropWords))
        }
    }

    private func page(_ run: SpotRun, @ViewBuilder header: @escaping () -> some View = { EmptyView() }) -> some View {
        GeometryReader { window in
            let peek = model.floatPeek(of: id)
            let width = window.size.width - (peek == nil ? 0 : SpotTokens.peekWidth)
            let top = kind == .window ? 0 : SheetTop.bare.contentTop
            let room = CGSize(width: width - 2 * SpotTokens.padding, height: max(window.size.height - top - SpotTokens.padding, 0))
            HStack(spacing: 0) {
                VStack(alignment: .leading, spacing: SpotTokens.rowGap) {
                    header()
                    SpotSheetBody(panel: run.panel, host: FloatHost(model: model, run: run), size: room)
                }
                .padding(kind == .window ? [.horizontal, .bottom] : .all, SpotTokens.padding)
                .frame(width: width, height: window.size.height, alignment: .topLeading)
                if let peek {
                    PeekFace(model: model, peek: peek)
                        .frame(width: SpotTokens.peekWidth, height: window.size.height)
                }
            }
        }
        .environment(\.spotNode.variants, kind == .menuItem ? [.sheet, .menubarSheet] : [.sheet])
    }

    private func header(_ entry: SpotsModel.Entry, _ run: SpotRun) -> some View {
        HStack(spacing: SpotTokens.wordsGap) {
            FloatGlyph(model: model, entry: entry, run: run)
            SpotSheetTitle(title: run.shownState.title, subtitle: run.shownState.subtitle)
            Spacer(minLength: 0)
            if run.panel?.holdsParts == true, let words = model.peekWords(of: id, in: .float) {
                SpotRoundButton(icon: .symbol("sidebar.right"), label: words) { model.togglePeek(of: id, in: .float) }
                    .help("⌘P")
            }
            if kind != .menuItem { SpotRoundButton(icon: .symbol("xmark"), label: "Close") { model.land(id) } }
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
