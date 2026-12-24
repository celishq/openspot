import OpenspotCore
import SwiftUI

extension SettingsView {
    func settingLine(_ row: SettingRow) -> some View {
        Group {
            if row.kind == .files || row.kind == .list || row.kind == .channels {
                VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
                    HStack(spacing: SpotTokens.pageValueGap) {
                        rowTile(row)
                        titled(row.title, row.detail ?? "")
                    }
                    if row.kind == .files {
                        SettingsFolderTable(row: row, book: book)
                    } else if row.kind == .channels {
                        SettingsChannelTable(row: row, book: book)
                    } else {
                        SettingsValueTable(row: row, book: book)
                    }
                }
            } else if row.kind == .choice, row.pictures != nil {
                VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
                    HStack(spacing: SpotTokens.pageValueGap) {
                        rowTile(row)
                        titled(row.title, row.detail ?? "")
                    }
                    SettingsPictureChoice(row: row, chosen: choice(row))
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
            AppIcon(side: SpotTokens.pageRowTile)
        } else if let spot = book.spots.standing(row.spot)?.spot, row.icon == spot.picture {
            SpotIcon(spot: spot, side: SpotTokens.pageRowTile)
        } else {
            let side = SpotTokens.pageRowTile
            let color = row.section.map(SpotTheme.settings) ?? SpotTheme.settingsSpot(row.spot, symbol: book.spots.standing(row.spot)?.spot.symbol)
            if let logo = Icon(text: row.icon)?.logo {
                LogoTile(logo: logo, side: side)
            } else if let icon = Icon(text: row.icon), icon.symbol == nil {
                IconTile(color: color, side: side) {
                    PictureMark(icon: icon, size: (side * SpotType.pageTileBox).rounded())
                        .foregroundStyle(SpotTheme.settingsTileInk)
                        .tileMarkShadow()
                }
            } else {
                IconTile(symbol: row.icon, color: color, side: side)
            }
        }
    }

    private func valueLine(_ row: SettingRow) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            rowTile(row)
            titled(row.title, row.detail ?? "")
                .frame(minWidth: row.isSegmented ? SpotTokens.pageTitleMinWidth : nil, alignment: .leading)
            Spacer(minLength: SpotTokens.pageValueGap)
            if book.value(of: row) == .unread {
                SettingsWaitMark()
            } else {
                value(of: row)
                    .layoutPriority(1)
            }
        }
    }

    func textField(_ row: SettingRow) -> some View {
        TextField("", text: draft(row), prompt: Text(row.default ?? SettingValue.unset.word))
            .labelsHidden()
            .focused($field, equals: row.item)
            .onSubmit {
                submit(row, drafts[row.item] ?? row.value ?? "")
                field = nil
            }
            .onKeyPress(.escape) { leave(row) }
    }

    @ViewBuilder
    func value(of row: SettingRow) -> some View {
        switch row.kind {
        case .key:
            keycaps(row)
        case .toggle:
            switchToggle("", isOn: Binding(get: { book.value(of: row).isOn }, set: { isOn in act { await $0.set(row, on: isOn) } }))
        case .field, .text:
            textField(row)
                .textFieldStyle(.roundedBorder)
                .frame(width: SpotTokens.pageFieldWidth)
        case .choice where row.isSegmented:
            ViewThatFits(in: .horizontal) {
                SpotSegments(row.title, selection: choice(row), choices: row.choices)
                menu(row)
            }
        case .choice where !row.choices.isEmpty:
            menu(row)
        case .form:
            Button("Choose…") { model.chooseSetting(row.key, of: row.spot) }
        case .file:
            SettingsFileField(row: row, book: book)
        case .secret:
            SettingsSecretField(row: row, book: book)
        default:
            Text(book.value(of: row).word).foregroundStyle(.secondary)
        }
    }

    private func menu(_ row: SettingRow) -> some View {
        Picker("", selection: choice(row)) {
            if book.value(of: row) == .unset { Text(SettingValue.unset.word).tag("") }
            ForEach(row.choices, id: \.self) { Text($0).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize()
    }

    private func choice(_ row: SettingRow) -> Binding<String> {
        Binding(get: { book.value(of: row).text }, set: { submit(row, $0) })
    }

    private func draft(_ row: SettingRow) -> Binding<String> {
        Binding(get: { drafts[row.item] ?? row.value ?? "" }, set: { drafts[row.item] = row.draft($0) })
    }

    private func submit(_ row: SettingRow, _ value: String) {
        drafts[row.item] = nil
        act { await $0.set(row, to: value) }
    }

    private func leave(_ row: SettingRow) -> KeyPress.Result {
        if drafts[row.item] != nil { drafts[row.item] = nil }
        field = nil
        return .handled
    }

    func title(of section: SettingsPage.Section) -> some View {
        title(.lead, EmptyView(), section.title, section.line) {}
    }

    func row<Content: View>(open page: SettingsPage, @ViewBuilder _ content: () -> Content) -> some View {
        row(action: { model.openSettingsPage(page) }, content)
    }
}
