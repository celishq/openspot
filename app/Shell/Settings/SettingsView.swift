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
    @State var channel: String?
    @State var channelName = ""
    @State var asksNewAddress = false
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
        .sheet(isPresented: Binding(get: { model.settingsForm != nil }, set: { if !$0 { model.cancelSettingsForm() } })) {
            if let session = model.settingsForm { SettingsFormSheet(model: model, session: session) }
        }
        .sheet(isPresented: Binding(get: { step != nil }, set: { if !$0 { step = nil } })) { SettingsAccountSheet(book: book, step: $step) }
    }

    private var window: some View {
        PageForm(scroll: scroll, page: model.hub.page.place, visit: 0, target: model.hub.page.mark) {
            switch model.hub.page {
            case .overview: EmptyView()
            case .settings(let page, _): content(of: page).environment(\.keepsIcons, true)
            case .store: HubStorePage(model: model, item: inspected)
            }
        }
        .overlay {
            if case .store = model.hub.page, let store = model.hubStore, store.isFetchingPage, store.page?.id == inspected.id {
                ProgressView()
            }
        }
    }

    @ViewBuilder
    private func content(of page: SettingsPage) -> some View {
        switch page {
        case .top(.access): accessPage
        case .top(.attention): Group { title(of: .attention); needsYou }
        case .top(.keyboard): keyboardPage
        case .top(.look): lookPage
        case .top(.contextMenu): contextMenuPage
        case .top(.channels): channelsPage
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
