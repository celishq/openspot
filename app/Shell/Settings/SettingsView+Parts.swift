import OpenspotCore
import SwiftUI

extension SettingsView {
    var results: some View {
        let found = book.found
        return Group {
            if found.isEmpty {
                empty("magnifyingglass", "No Results for “\(book.query)”", "Check the spelling, or try other words.")
            } else {
                title(.heading, EmptyView(), "Results for “\(book.query)”", "") {}
            }
            if !found.accesses.isEmpty {
                group("Permissions") {
                    lines(found.accesses) { access in
                        accessLine(access) { SettingsAccessMark(status: access.status) }
                    }
                }
            }
            if !found.standings.isEmpty {
                group("Spots") {
                    lines(found.standings) { spotLine($0) }
                }
            }
            if !found.rows.isEmpty {
                group("Settings") {
                    lines(found.rows) { row in
                        if row.kind == .key {
                            keyLine(row, isOutOfSpot: true)
                        } else {
                            self.row(action: { book.reveal(row) }) {
                                Text("\(row.name) · \(row.title)")
                                    .lineLimit(1)
                                Spacer(minLength: SpotTokens.settingsTrailingGap)
                                if row.kind != .secret {
                                    Text(book.value(of: row).word).foregroundStyle(.secondary).lineLimit(1)
                                }
                                chevron
                            }
                        }
                    }
                }
            }
        }
    }

    func settingLine(_ row: SettingRow) -> some View {
        Group {
            if row.kind == .files || row.kind == .list {
                VStack(alignment: .leading, spacing: SpotTokens.settingsTrailingGap) {
                    HStack(spacing: SpotTokens.settingsValueGap) {
                        rowTile(row)
                        titled(row.title, row.detail ?? "")
                    }
                    if row.kind == .files {
                        SettingsFolderTable(row: row, book: book)
                    } else {
                        SettingsValueTable(row: row, book: book)
                    }
                }
            } else {
                valueLine(row)
            }
        }
        .settingsTarget(row.item, of: book)
    }

    @ViewBuilder
    func rowTile(_ row: SettingRow) -> some View {
        if row.isOfApp, row.kind == .key {
            AppIconTile(side: SpotTokens.settingsRowTile)
        } else if let spot = book.spots.standing(row.spot)?.spot, row.icon == spot.picture {
            SettingsSpotIcon(spot: spot, side: SpotTokens.settingsRowTile)
        } else {
            SettingsTile(symbol: row.icon, color: row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(row.spot, symbol: book.spots.standing(row.spot)?.spot.symbol), side: SpotTokens.settingsRowTile)
        }
    }

    private func valueLine(_ row: SettingRow) -> some View {
        HStack(spacing: SpotTokens.settingsValueGap) {
            rowTile(row)
            titled(row.title, row.detail ?? "")
            Spacer(minLength: SpotTokens.settingsValueGap)
            if book.value(of: row) == .unread {
                SettingsWaitMark()
            } else {
                value(of: row)
            }
        }
    }

    @ViewBuilder
    private func value(of row: SettingRow) -> some View {
        switch row.kind {
        case .key:
            keycaps(row)
        case .toggle:
            switchToggle("", isOn: Binding(get: { book.value(of: row).isOn }, set: { isOn in act { await $0.set(row, on: isOn) } }))
        case .field, .text:
            TextField("", text: draft(row), prompt: Text(row.default ?? SettingValue.unset.word))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.settingsFieldWidth)
                .onSubmit { submit(row, drafts[row.item] ?? row.value ?? "") }
        case .choice where row.isSegmented:
            SpotSegments(row.title, selection: choice(row), choices: row.choices)
        case .choice where !row.choices.isEmpty:
            Picker("", selection: choice(row)) {
                if book.value(of: row) == .unset { Text(SettingValue.unset.word).tag("") }
                ForEach(row.choices, id: \.self) { Text($0).tag($0) }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .fixedSize()
        case .form:
            Button("Choose…") { model.chooseSetting(row.key, of: row.spot) }
        case .secret:
            SecureField(book.value(of: row).word, text: draft(row, blank: true))
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.settingsFieldWidth)
                .onSubmit { keep(row) }
                .onKeyPress(.delete) {
                    guard (drafts[row.item] ?? "").isEmpty, book.value(of: row) != .unset else { return .ignored }
                    act { await $0.remove(row) }
                    return .handled
                }
        default:
            Text(book.value(of: row).word).foregroundStyle(.secondary)
        }
    }

    private func choice(_ row: SettingRow) -> Binding<String> {
        Binding(get: { book.value(of: row).text }, set: { submit(row, $0) })
    }

    private func draft(_ row: SettingRow, blank: Bool = false) -> Binding<String> {
        Binding(get: { drafts[row.item] ?? (blank ? "" : row.value ?? "") }, set: { drafts[row.item] = $0 })
    }

    private func submit(_ row: SettingRow, _ value: String) {
        drafts[row.item] = nil
        act { await $0.set(row, to: value) }
    }

    private func keep(_ row: SettingRow) {
        guard let value = drafts[row.item], !value.isEmpty else { return }
        drafts[row.item] = nil
        act { await $0.keep(secret: value, of: row) }
    }

    func title(of section: SettingsPage.Section) -> some View {
        title(.lead, EmptyView(), section.title, section.line) {}
    }

    func row<Content: View>(open page: SettingsPage, @ViewBuilder _ content: () -> Content) -> some View {
        row(action: { inspected == nil ? book.go(page) : model.openSettingsPage(page) }, content)
    }
}
