import OpenspotCore
import SwiftUI

extension SettingsView {
    var accessPage: some View {
        let needed = book.access.needed
        let rest = book.access.unneeded
        return Group {
            title(.lead, EmptyView(), SettingsPage.Section.access.title, SettingsPage.Section.access.line, link: PageLink(title: "How Access Works…") { isAboutShown = true }) {}
            if !needed.isEmpty {
                group("Privacy & Security") {
                    lines(needed) { access in
                        row(open: .accessOf(access.id)) {
                            SettingsTile(access: access.id, side: SpotTokens.settingsRowTile)
                            Text(access.id.title)
                                .lineLimit(1)
                            Spacer(minLength: SpotTokens.settingsTrailingGap)
                            SettingsAccessMark(status: access.status, showsAllowed: false)
                            chevron
                        }
                    }
                }
            }
            if !rest.isEmpty {
                folding("Not Used by Any Spot", rest, isFolded: $isFolded) { access in
                    row(open: .accessOf(access.id)) {
                        SettingsTile(access: access.id, side: SpotTokens.settingsRowTile)
                        Text(access.id.title)
                            .lineLimit(1)
                        Spacer(minLength: SpotTokens.settingsTrailingGap)
                        chevron
                    }
                }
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
        SettingsExplainer(title: "How access works", line: "A spot uses a feature of your Mac only through Openspot, and only after you allow it once.", facts: MacAccess.about, states: SpotReadiness.explained) { isAboutShown = false }
            .fixedSize(horizontal: false, vertical: true)
            .padding(SpotTokens.settingsSheetPadding)
            .frame(width: SpotTokens.settingsSheetWidth, alignment: .leading)
    }

    @ViewBuilder
    func fix(_ standing: SpotStanding) -> some View {
        if standing.readiness == .review, let use = standing.lock.refused.first {
            Button(standing.readiness.fix ?? "") { act { await $0.review(standing.id, use: use) } }
        } else {
            Button(standing.readiness.fix ?? "") { act { await $0.allow(standing.id) } }
        }
    }

    func accessLine(_ access: AccessList.Entry) -> some View {
        row(open: .accessOf(access.id)) {
            SettingsTile(access: access.id, side: SpotTokens.settingsRowTile)
            Text(access.id.title)
                .lineLimit(1)
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            if !access.isAllowed, access.status != .unread {
                Button("Allow") { act { await $0.allow(access: access.id) } }
            } else {
                SettingsAccessMark(status: access.status)
            }
            chevron
        }
    }
}
