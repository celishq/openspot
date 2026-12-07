import OpenspotCore
import SwiftUI

extension SettingsView {
    var accessPage: some View {
        let needed = book.access.needed
        let rest = book.access.unneeded
        return Group {
            title(.lead, EmptyView(), SettingsPage.Section.access.title, SettingsPage.Section.access.line, link: PageLink(title: "How Permissions Work…") { isAboutShown = true }) {}
            if !needed.isEmpty {
                group("Privacy & Security") {
                    lines(needed) { access in
                        accessLine(access) { SettingsAccessMark(status: access.status, showsAllowed: false) }
                    }
                }
            }
            if !rest.isEmpty {
                folding("Not Used by Any Spot", rest, isFolded: $isFolded) { accessLine($0) {} }
            }
        }
    }

    func accessPage(of access: AccessList.Entry) -> some View {
        let needers = access.spots.compactMap(book.spots.standing)
        let maybes = access.maybe.compactMap(book.spots.standing)
        return Group {
            title(.card, SettingsTile(access: access.id, side: SpotTokens.settingsCompactTile), access.id.title, "\(access.id.purpose) \(access.status.sentence)") {
                if !access.isAllowed {
                    Button("Allow…") { act { await $0.allow(access: access.id) } }
                        .buttonStyle(.borderedProminent)
                }
            }
            if needers.isEmpty {
                empty("square.dashed", "No Spots Use This", "A spot that needs \(access.id.title) shows here once you add it.")
            } else {
                group("Spots Using This") {
                    lines(needers) { spotLine($0) }
                }
            }
            if !maybes.isEmpty {
                group("Spots That May Ask") {
                    lines(maybes) { spotLine($0) }
                }
            }
        }
    }

    var about: some View {
        SettingsExplainer(symbol: SettingsPage.Section.access.symbol, color: SpotTheme.settings(.access), title: "How Permissions Work", line: "Spots use your Mac’s features only with your permission.", facts: MacAccess.about, states: SpotReadiness.explained) { isAboutShown = false }
            .fixedSize(horizontal: false, vertical: true)
            .settingsSheet()
    }

    @ViewBuilder
    func fix(_ standing: SpotStanding) -> some View {
        if let fix = standing.fix {
            if standing.readiness == .review, let use = standing.lock.refused.first {
                Button(fix) { act { await $0.review(standing.id, use: use) } }
            } else {
                Button(fix) { act { await $0.allow(standing.id) } }
            }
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
            SettingsTile(access: access.id, side: SpotTokens.settingsRowTile)
            Text(access.id.title)
                .lineLimit(1)
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            state()
            chevron
        }
    }
}
