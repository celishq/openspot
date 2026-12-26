import OpenspotCore
import SwiftUI

protocol SettingsPageView: PageView {
    var model: SpotsModel { get }
}

extension SettingsPageView {
    var book: SettingsBook {
        model.settingsBook
    }

    func act(_ work: @escaping @MainActor (SettingsBook) async -> Void) {
        let book = book
        Task { await work(book) }
    }

    func title(of section: SettingsPage.Section) -> some View {
        title(.lead, EmptyView(), section.title, section.line) {}
    }

    func lead(of section: SettingsPage.Section) -> some View {
        lineText(section.line)
            .font(SpotType.pageLead)
            .textCase(nil)
    }

    func row<Content: View>(open page: SettingsPage, @ViewBuilder _ content: () -> Content) -> some View {
        row(action: { model.openSettingsPage(page) }, content)
    }

    func hiddenLine(_ row: SearchRow, _ line: String) -> some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            titled(row.title, line)
            Spacer(minLength: SpotTokens.pageTrailingGap)
            Button("Show in Search") { model.changeSearch(.unhide(row)) }
        }
    }

    func accessLine(_ access: AccessList.Entry) -> some View {
        accessLine(access) {
            if !access.isAllowed, access.status != .unread {
                Button("Allow") { act { await $0.allow(access: access.id) } }
            } else {
                SettingsAccessMark(status: access.status)
            }
        }
    }

    func accessLine(_ access: AccessList.Entry, @ViewBuilder state: () -> some View) -> some View {
        row(open: .accessOf(access.id)) {
            IconTile(access: access.id, side: SpotTokens.pageRowTile)
            Text(access.id.title)
                .lineLimit(1)
            Spacer(minLength: SpotTokens.pageTrailingGap)
            state()
            chevron
        }
    }
}
