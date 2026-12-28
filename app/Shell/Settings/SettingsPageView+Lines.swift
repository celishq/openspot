import OpenspotCore
import SwiftUI

extension SettingsPageView {
    func settingLine(_ row: SettingRow) -> some View {
        Group {
            if row.kind == .files || row.kind == .list || row.kind == .channels {
                VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
                    HStack(spacing: SpotTokens.pageValueGap) {
                        rowTile(row)
                        described(row)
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
                        described(row)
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
    private func described(_ row: SettingRow) -> some View {
        if row.group == .reach {
            titled(row.title, row.detail ?? "")
        } else {
            HStack(spacing: SpotTokens.pageValueGap) {
                Text(row.title)
                    .lineLimit(1)
                if let detail = row.detail {
                    SettingsInfo(text: detail)
                }
            }
        }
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
            described(row)
                .fixedSize(horizontal: row.isSegmented && row.followsApp, vertical: false)
                .frame(minWidth: row.isSegmented && !row.followsApp ? SpotTokens.pageTitleMinWidth : nil, alignment: .leading)
            Spacer(minLength: SpotTokens.pageValueGap)
            if book.value(of: row) == .unread {
                SettingsWaitMark()
            } else {
                value(of: row)
                    .layoutPriority(row.kind == .sound ? 0 : 1)
            }
        }
    }

    @ViewBuilder
    func value(of row: SettingRow) -> some View {
        switch row.kind {
        case .key:
            keycaps(row)
        case .toggle:
            switchToggle("", isOn: Binding(get: { book.value(of: row).isOn }, set: { isOn in act { await $0.set(row, on: isOn) } }))
        case .field, .text:
            SettingTextField(row: row, book: book, isBoxed: false)
        case .sound:
            SettingsSoundField(row: row, book: book)
        case .choice where row.isSegmented:
            ViewThatFits(in: .horizontal) {
                SpotSegments(row.title, selection: choice(row), options: row.segments)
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
            if row.followsApp {
                SettingsDefaultChoice(row: row)
            } else if book.value(of: row) == .unset { Text(SettingValue.unset.word).tag("") }
            ForEach(row.choices, id: \.self) { Text($0).tag($0) }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .fixedSize(horizontal: !row.followsApp, vertical: true)
    }

    private func choice(_ row: SettingRow) -> Binding<String> {
        Binding(get: { row.followsApp ? book.chosen(row) ?? "" : book.value(of: row).text }, set: { value in act { await $0.choose(value, for: row) } })
    }

    func keyLine(_ row: SettingRow, isOutOfSpot: Bool = false, isAmongRemovable: Bool = false) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            if isOutOfSpot, let spot = book.spots.standing(row.spot)?.spot {
                SpotIcon(spot: spot, side: SpotTokens.pageRowTile)
            } else {
                rowTile(row)
            }
            titled(isOutOfSpot ? "\(row.name) · \(row.title)" : row.shortcutTitle, book.rows.keyNote(of: row.item) ?? "")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            if !isOutOfSpot, let act = row.act, canTry(act, of: row.spot) {
                Button("Try") { model.tryKey(act, of: row.spot) }
                    .fixedSize()
            }
            keycaps(row)
            if isAmongRemovable { removeMark.hidden() }
        }
        .settingsTarget(row.item, of: book)
    }

    var removeMark: some View {
        Image(systemName: "minus.circle").foregroundStyle(.secondary)
    }

    private func canTry(_ act: GlobalKey.Act, of id: String) -> Bool {
        switch act {
        case .open: book.spots.standing(id)?.spot.opensSettings == false
        case .float: true
        case .command: false
        }
    }

    func keycaps(_ row: SettingRow) -> some View {
        let caps = book.value(of: row).caps
        let clash = book.rows.clash(of: row.item) != nil
        let isRecording = book.recording == row.item
        let ink: Color = isRecording ? .accentColor : clash ? SpotTheme.settingsClash : caps.isEmpty ? .secondary : .primary
        return ZStack(alignment: .trailing) {
            Button {
                book.startRecording(row)
            } label: {
                Text(isRecording ? (row.isSpotKey ? "Type Shortcut or Shake" : "Type Shortcut") : caps.isEmpty ? "Record Shortcut" : caps.joined())
                    .font(caps.isEmpty || isRecording ? SpotType.pageLine : SpotType.pageCap)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .frame(maxWidth: SpotTokens.pageRecordWidth, minHeight: SpotTokens.pageRecordHeight, maxHeight: SpotTokens.pageRecordHeight)
                    .modifier(SettingsControlBox(isActive: isRecording, isClash: clash))
            }
            .buttonStyle(.plain)
            .modifier(SpotShake(count: { [book] in book.clashes(of: row.item) }))
            .help(isRecording ? "Press Esc to keep the shortcut, or Delete to remove it" : row.isSpotKey ? "Record a shortcut, a tap of one key such as ⌥, or a shake of the mouse" : "Record a new shortcut")
            if !caps.isEmpty, !isRecording {
                Button { act { await $0.remove(row) } } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(SpotType.pageLine)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .padding(.trailing, SpotTokens.pageRecordClear)
                .help("Remove the shortcut")
            }
        }
    }
}
