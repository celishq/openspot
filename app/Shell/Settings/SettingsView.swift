import AppKit
import OpenspotCore
import SwiftUI

struct SettingsView: PageView {
    let model: SpotsModel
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

    var book: SettingsBook {
        model.settingsBook
    }

    var body: some View {
        PageWindow(
            title: book.title,
            isTitleFixed: true,
            page: shown,
            visit: book.trail.now.visit,
            reveal: reveal,
            target: book.target,
            query: Binding(get: { book.query }, set: { book.search($0) }),
            back: book.trail.back.isEmpty ? nil : { book.goBack() },
            forward: book.trail.forward.isEmpty ? nil : { book.goForward() },
            submit: { book.openFirst() }
        ) {
            sidebar
        } content: {
            content
        }
        .overlay(alignment: .bottom) { SettingsNoteView(book: book) }
        .task { if let screen = NSScreen.main { wallpaper = await DesktopPicture.small(for: screen) } }
        .onChange(of: book.recording == nil) { _, isIdle in HotKey.pause(!isIdle) }
        .onDisappear { HotKey.pause(false) }
        .sheet(isPresented: $isAboutShown) { about }
        .sheet(isPresented: $isThemeAsked) { themeForm }
        .sheet(isPresented: Binding(get: { model.settingsForm != nil }, set: { if !$0 { model.cancelSettingsForm() } })) {
            if let session = model.settingsForm { SettingsFormSheet(model: model, session: session) }
        }
        .sheet(isPresented: Binding(get: { step != nil }, set: { if !$0 { step = nil } })) { SettingsAccountSheet(book: book, step: $step) }
    }

    private var shown: String {
        book.isSearching ? "search/\(book.query)" : book.page.place
    }

    private var reveal: CGFloat {
        switch book.page {
        case _ where book.isSearching: PageTitle.heading.reveal
        case .account: SpotTokens.settingsCardReveal
        case .accessOf, .spotOf: PageTitle.card.reveal
        case .top: PageTitle.lead.reveal
        }
    }

    private var sidebar: some View {
        List(selection: chosen) {
            accountRow
                .tag(SettingsPage.account)
            ForEach(SettingsPage.Section.allCases.filter { $0 != .attention || !book.spots.waiting.isEmpty }) { section in
                let count = section == .attention ? book.spots.waiting.count : 0
                PageSidebarRow(title: section.title) {
                    SettingsTile(symbol: section.symbol, color: SpotTheme.settings(section), side: SpotTokens.settingsSectionTile)
                } trailing: {
                    if count > 0 {
                        Text("\(count)")
                            .font(SpotType.settingsBadge)
                            .foregroundStyle(SpotTheme.settingsBadgeInk)
                            .frame(minWidth: SpotTokens.settingsBadge, minHeight: SpotTokens.settingsBadge)
                            .background(SpotTheme.settingsBadge, in: Circle())
                    }
                }
                .tag(SettingsPage.top(section))
            }
            if !book.shownSpots.isEmpty {
                Section("Spots") {
                    ForEach(book.shownSpots) { standing in
                        PageSidebarRow(title: standing.title) {
                            SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsSectionTile)
                        } trailing: {
                            SettingsSpotMark(readiness: standing.readiness)
                        }
                        .tag(SettingsPage.spotOf(standing.id))
                    }
                }
            }
        }
        .listStyle(.sidebar)
        .tint(SpotTheme.settingsSelection)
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
