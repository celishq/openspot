import AppKit
import OpenspotCore
import SwiftUI

struct SettingsView: PageView {
    let model: SpotsModel
    let inspected: HubListItem
    @Environment(\.colorScheme) var colorScheme
    @State var isFolded = true
    @State var isAboutShown = false
    @State var isThemeAsked = false
    @State var themeWish = ""
    @State var isThemeCopied = false
    @State var drafts: [String: String] = [:]
    @FocusState var field: String?
    @State var step: SettingsAccountSheet.Step?
    @State var isUnsetFolded = true
    @State var editsChop = false
    @State var wallpaper: CGImage?
    @State private var shakeWatch: SpotShakeWatch?
    @State private var scroll = PageScroll()

    var book: SettingsBook {
        model.settingsBook
    }


    var body: some View {
        window
        .overlay(alignment: .bottom) { SettingsNoteView(book: book) }
        .task {
            guard let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.small(for: screen)
        }
        .onChange(of: book.recording == nil) { _, isIdle in
            HotKey.pause(!isIdle)
            shakeWatch?.stop()
            shakeWatch = isIdle ? nil : SpotShakeWatch { [book] in book.recordShake() }
        }
        .onDisappear {
            HotKey.pause(false)
            shakeWatch?.stop()
            shakeWatch = nil
        }
        .sheet(isPresented: $isAboutShown) { about.onExitCommand { isAboutShown = false } }
        .pageSheet(isPresented: $isThemeAsked) { themeForm }
        .sheet(isPresented: Binding(get: { model.settingsForm != nil || model.listForm != nil }, set: { if !$0 { model.cancelSettingsForm() } })) {
            if let session = model.settingsForm {
                let color = SpotTheme.settingsSpot(session.entry.id, symbol: session.entry.spot.symbol)
                SettingsFormSheet(model: model, draft: session.draft, color: color) { SpotIcon(spot: session.entry.spot, side: SpotTokens.dialogTile) }
            } else if let list = model.listForm {
                let color = list.row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(list.row.spot)
                SettingsFormSheet(model: model, draft: list.draft, color: color) { IconTile(symbol: list.row.icon, color: color, side: SpotTokens.dialogTile) }
            }
        }
        .sheet(isPresented: Binding(get: { step != nil }, set: { if !$0 { step = nil } })) { SettingsAccountSheet(book: book, step: $step) }
    }

    private var window: some View {
        PageForm(scroll: scroll, page: isStorePage ? inspected.id : book.page.place, visit: 0, target: isStorePage ? nil : book.target) {
            if isStorePage {
                HubStorePage(model: model, item: inspected)
            } else {
                content
                    .environment(\.keepsIcons, true)
            }
        }
        .overlay {
            if isStorePage, let store = model.hubStore, store.isFetchingPage, store.page?.id == inspected.id {
                ProgressView()
            }
        }
    }

    private var isStorePage: Bool {
        if case .store = inspected.kind { true } else { false }
    }

    @ViewBuilder
    private var content: some View {
        switch book.page {
        case .top(.access): accessPage
        case .top(.attention): Group { title(of: .attention); needsYou }
        case .top(.keyboard): keyboardPage
        case .top(.look): lookPage
        case .top(.contextMenu): contextMenuPage
        case .top(.developer): developerPage
        case .top(.account): accountPage
        case .top(let section): sectionPage(section)
        case .accessOf(let id): book.access.access(id).map { accessPage(of: $0) }
        case .spotOf(let id): book.spots.standing(id).map { spotPage(of: $0) }
        }
    }

    func act(_ work: @escaping @MainActor (SettingsBook) async -> Void) {
        let book = book
        Task { await work(book) }
    }
}
