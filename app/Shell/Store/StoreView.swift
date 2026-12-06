import OpenspotCore
import SwiftUI

struct StoreView: PageView {
    let store: Store
    let model: SpotsModel?
    var drawsModal = false
    @State var areFilesFolded = true
    @State var allSigners: String?
    @State private var shownAsk: StoreAsk?
    @State private var shownModal: StorePage?
    @State var drag = StoreDrag()

    var body: some View {
        if drawsModal, let page = store.page {
            modal(page)
        } else {
            asking(window, over: false)
        }
    }

    private var window: some View {
        PageWindow(
            title: store.title,
            isTitleFixed: true,
            page: shown,
            visit: store.visit,
            reveal: (listed == nil ? PageTitle.lead : PageTitle.card).reveal,
            query: Binding(get: { store.query }, set: { store.search($0) }),
            back: store.back.isEmpty ? nil : { Task { await store.goBack() } },
            forward: store.forward.isEmpty ? nil : { Task { await store.goForward() } }
        ) {
            StoreSidebar(store: store, drag: drag)
        } content: {
            if let page = listed {
                spotPage(page)
            } else {
                placePage
            }
        }
        .overlay { StoreCarriedCard(drag: drag, cards: store.cards) }
        .sheet(isPresented: Binding(get: { store.isModal }, set: { if !$0 { store.closeModal() } })) {
            if let page = store.page ?? shownModal { asking(modal(page), over: true) }
        }
        .onChange(of: store.page) { _, page in if store.isModal, let page { shownModal = page } }
        .onChange(of: store.ask) { _, ask in if let ask { shownAsk = ask } }
        .onChange(of: store.page?.id) {
            areFilesFolded = true
        }
    }

    private func modal(_ page: StorePage) -> some View {
        Form {
            spotPage(page)
        }
        .formStyle(.grouped)
        .contentMargins(.horizontal, SpotTokens.pageMargin, for: .scrollContent)
        .safeAreaInset(edge: .bottom, spacing: 0) {
            HStack {
                Spacer(minLength: 0)
                Button("Cancel") { store.closeModal() }
                    .keyboardShortcut(.cancelAction)
                    .controlSize(.large)
            }
            .padding(SpotTokens.settingsSheetPadding)
            .background(.bar)
            .overlay(alignment: .top) { Divider() }
        }
        .frame(width: SpotTokens.storeModalSize.width, height: SpotTokens.storeModalSize.height)
    }

    private func asking(_ content: some View, over isModal: Bool) -> some View {
        content.sheet(isPresented: Binding(get: { store.ask != nil && store.isModal == isModal }, set: { if !$0 { store.dismissAsk() } })) {
            if let ask = store.ask ?? shownAsk { StoreAskView(store: store, ask: ask) }
        }
    }

    private var listed: StorePage? {
        store.isModal ? nil : store.page
    }

    private var shown: String {
        "\(store.title)/\(listed?.id ?? "")/\(store.query)"
    }
}
