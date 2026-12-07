import AppKit
import OpenspotCore
import SwiftUI

struct SettingsView: PageView {
    let model: SpotsModel
    var hasSidebar = true
    @Environment(\.colorScheme) var colorScheme
    @State var isFolded = true
    @State var isAboutShown = false
    @State var isThemeAsked = false
    @State var themeWish = ""
    @State var isThemeCopied = false
    @State var drafts: [String: String] = [:]
    @State var step: SettingsAccountSheet.Step?
    @State var contextType = Thing.ContentType.file
    @State var hoveredLook: String?
    @State var isDeveloperOpen = false
    @State var isUnsetFolded = true
    @State var wallpaper: CGImage?
    @State var blurredWallpaper: CGImage?

    var book: SettingsBook {
        model.settingsBook
    }

    @State var scroll = PageScroll()
    @FocusState var isSearching: Bool

    var body: some View {
        Group {
            if hasSidebar {
                tabbed
            } else {
                window
            }
        }
        .overlay(alignment: .bottom) { SettingsNoteView(book: book) }
        .task {
            guard let screen = NSScreen.main else { return }
            wallpaper = await DesktopPicture.small(for: screen)
            blurredWallpaper = await DesktopPicture.blurred(for: screen)
        }
        .onChange(of: book.recording == nil) { _, isIdle in HotKey.pause(!isIdle) }
        .onDisappear { HotKey.pause(false) }
        .pageSheet(isPresented: $isAboutShown) { about }
        .pageSheet(isPresented: $isThemeAsked) { themeForm }
        .pageSheet(isPresented: Binding(get: { model.settingsForm != nil }, set: { if !$0 { model.cancelSettingsForm() } })) {
            if let session = model.settingsForm { SettingsFormSheet(model: model, session: session) }
        }
        .pageSheet(isPresented: Binding(get: { step != nil }, set: { if !$0 { step = nil } })) { SettingsAccountSheet(book: book, step: $step) }
    }

    private var tabbed: some View {
        VStack(spacing: 0) {
            HStack(spacing: SpotTokens.settingsTabGap) {
                ForEach(book.tabs, id: \.self) { tab in
                    SettingsTabButton(tab: tab, isChosen: book.query.isEmpty && book.page.tab == tab, count: tab == .section(.attention) ? book.spots.waiting.count : 0) {
                        book.go(tab: tab)
                    }
                }
                Spacer(minLength: SpotTokens.settingsTabGap)
                PageSearchField(query: Binding(get: { book.query }, set: { book.search($0) }), isSearching: $isSearching, submit: { book.openFirst() })
                    .frame(width: SpotTokens.settingsTabSearch)
            }
            .padding(.horizontal, SpotTokens.pageMargin)
            .frame(height: SpotTokens.settingsTabBar)
            Divider()
            HStack(spacing: 0) {
                if book.query.isEmpty, book.page.tab == .spots {
                    spotList
                        .frame(width: SpotTokens.settingsSidebarIdeal)
                    Divider()
                }
                PageForm(scroll: scroll, page: shown, visit: book.trail.now.visit, target: book.target) { content }
            }
        }
        .background {
            Group {
                Button("Find") { isSearching = true }
                    .keyboardShortcut("f", modifiers: .command)
                Button("Back") { book.goBack() }
                    .keyboardShortcut("[", modifiers: .command)
                    .disabled(book.trail.back.isEmpty)
                Button("Forward") { book.goForward() }
                    .keyboardShortcut("]", modifiers: .command)
                    .disabled(book.trail.forward.isEmpty)
            }
            .hidden()
        }
    }

    private var spotList: some View {
        List(selection: chosen) {
            ForEach(book.shownSpots) { standing in
                PageSidebarRow(title: standing.title) {
                    SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsSectionTile)
                } trailing: {
                    SettingsSpotMark(readiness: standing.readiness)
                }
                .tag(SettingsPage.spotOf(standing.id))
            }
        }
        .listStyle(.sidebar)
        .tint(SpotTheme.settingsSelection)
    }

    private var window: some View {
        PageWindow(
            title: book.title,
            page: shown,
            visit: book.trail.now.visit,
            target: book.target,
            query: Binding(get: { book.query }, set: { book.search($0) }),
            back: book.trail.back.isEmpty ? nil : { book.goBack() },
            forward: book.trail.forward.isEmpty ? nil : { book.goForward() },
            submit: { book.openFirst() },
            hasSidebar: hasSidebar
        ) {
            EmptyView()
        } content: {
            content
        }
    }

    private var shown: String {
        book.isSearching ? "search/\(book.query)" : book.page.place
    }

    private var accountRow: some View {
        let account = book.account
        return HStack(spacing: SpotTokens.settingsGroupGap) {
            SettingsAvatar(side: SpotTokens.settingsAccountTile, key: account?.signedIn == true ? account?.id : nil, chop: book.author?.chop ?? .plain)
            VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                Text(account?.signedIn == true ? account?.handle.map { "@\(AccountHandle($0)?.name ?? $0)" } ?? "Account" : "Sign In")
                    .fontWeight(.medium)
                    .lineLimit(1)
                Text("Account")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .padding(.vertical, SpotTokens.settingsAccountPadding / 2)
    }

    private var chosen: Binding<SettingsPage?> {
        Binding(
            get: { book.query.isEmpty ? book.mark : nil },
            set: { if let page = $0 { book.go(page) } }
        )
    }

    @ViewBuilder
    private var content: some View {
        if book.isSearching {
            results
        } else {
            switch book.page {
            case .top(.access): accessPage
            case .top(.attention): Group { title(of: .attention); needsYou }
            case .top(.keyboard): keyboardPage
            case .top(.look): lookPage
            case .top(.contextMenu): contextMenuPage
            case .account: accountPage
            case .top(let section): sectionPage(section)
            case .accessOf(let id): book.access.access(id).map { accessPage(of: $0) }
            case .spotOf(let id): book.spots.standing(id).map { spotPage(of: $0) }
            }
        }
    }

    func act(_ work: @escaping @MainActor (SettingsBook) async -> Void) {
        let book = book
        Task { await work(book) }
    }
}
