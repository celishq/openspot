import AppKit
import OpenspotCore
import SwiftUI

struct HubItemPage: View {
    let model: SpotsModel
    let item: HubListItem
    @State private var scroll = PageScroll()
    @State private var drafts = SettingDrafts()
    @State private var wallpaper: CGImage?
    @State private var isAboutShown = false
    @State private var wish = ThemeWish()
    @State private var step: SettingsAccountSheet.Step?

    private var book: SettingsBook {
        model.settingsBook
    }

    var body: some View {
        PageForm(scroll: scroll, page: model.hub.page.place, visit: 0, target: model.hub.page.mark) { content }
            .environment(drafts)
            .overlay {
                if case .store = model.hub.page, let store = model.hubStore, store.isFetchingPage, store.page?.id == item.id {
                    ProgressView()
                }
            }
            .overlay(alignment: .bottom) { SettingsNoteView(book: book) }
            .task {
                guard let screen = NSScreen.main else { return }
                wallpaper = await DesktopPicture.small(for: screen)
            }
            .modifier(ShortcutRecording(book: book))
            .sheet(isPresented: $isAboutShown) { about.onExitCommand { isAboutShown = false } }
            .pageSheet(isPresented: $wish.isAsked) { ThemeForm(book: book, wish: $wish) }
            .sheet(isPresented: Binding(get: { model.formPane.settings != nil }, set: { if !$0 { model.cancelSettingsForm() } })) {
                if let session = model.formPane.settings { SettingsFormSheet(model: model, session: session) }
            }
            .sheet(isPresented: Binding(get: { step != nil }, set: { if !$0 { step = nil } })) { SettingsAccountSheet(book: book, step: $step) }
    }

    @ViewBuilder
    private var content: some View {
        switch model.hub.page {
        case .overview: EmptyView()
        case .settings(let page, _): settings(page).environment(\.keepsIcons, true)
        case .store: HubStorePage(model: model, item: item)
        }
    }

    @ViewBuilder
    private func settings(_ page: SettingsPage) -> some View {
        switch page {
        case .top(.attention): SettingsAttentionPage(model: model)
        case .top(.account): SettingsAccountPage(model: model, step: $step)
        case .top(.general): SettingsGeneralPage(model: model)
        case .top(.look): SettingsLookPage(model: model, wish: $wish)
        case .top(.notifications): SettingsNotificationsPage(model: model)
        case .top(.keyboard): SettingsKeyboardPage(model: model)
        case .top(.contextMenu): SettingsContextMenuPage(model: model)
        case .top(.channels): SettingsChannelsPage(model: model)
        case .top(.agents): SettingsAgentsPage(model: model)
        case .top(.access): SettingsAccessPage(model: model, isAboutShown: $isAboutShown)
        case .top(.servers): SettingsServersPage(model: model)
        case .accessOf(let id): book.access.access(id).map { SettingsPermissionPage(model: model, access: $0) }
        case .spotOf(let id): book.spots.standing(id).map { HubSpotPage(model: model, item: item, standing: $0, wallpaper: wallpaper) }
        }
    }

    private var about: some View {
        DialogExplanation(symbol: SettingsPage.Section.access.symbol, color: SpotTheme.settings(.access), title: "How Permissions Work", line: "Spots use your Mac’s features only with your permission.", facts: MacAccess.about, states: SpotReadiness.explained) { isAboutShown = false }
    }
}
