import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func spotPage(of standing: SpotStanding) -> some View {
        if let inspected {
            ForEach(inspected.parts, id: \.self) { part in
                self.part(part, of: standing, inspected)
            }
        } else {
            title(.card, SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsCompactTile), standing.title, standing.detail) {
                fix(standing)
            }
            if let banner = standing.banner {
                self.banner(standing, banner.title, banner.line)
            }
            ForEach(book.rows.groups(of: standing.id)) { rows in
                if rows.id == SettingRows.placesGroup {
                    placesGroup(standing, rows)
                } else {
                    group(rows.id == SettingRows.ownGroup ? nil : rows.id) { lines(rows.rows) { settingLine($0) } }
                }
            }
            hiddenGroup(of: standing)
            permissionsGroup(of: standing)
        }
    }

    @ViewBuilder
    private func part(_ part: LibraryPart, of standing: SpotStanding, _ item: LibraryListItem) -> some View {
        switch part {
        case .stage, .title:
            LibraryHero(model: model, item: item, part: part, wallpaper: wallpaper)
        case .banner:
            if let banner = standing.banner {
                self.banner(standing, banner.title, banner.line)
            }
        case .settings:
            let rows = book.rows.ownRows(of: standing.id)
            if !rows.isEmpty {
                group(SettingRows.ownGroup) { lines(rows) { settingLine($0) } }
            }
        case .openIt:
            openItGroup(book.rows.openRows(of: standing.id, hasPanel: item.panelAct != nil), item)
        case .hidden:
            hiddenGroup(of: standing)
        case .permissions:
            permissionsGroup(of: standing)
        case .about:
            LibraryAbout(model: model, item: item)
        case .facts:
            EmptyView()
        }
    }

    @ViewBuilder
    private func permissionsGroup(of standing: SpotStanding) -> some View {
        if !standing.accesses.isEmpty {
            group("Permissions") {
                lines(standing.accesses.compactMap(book.access.access)) { accessLine($0) }
            }
        }
    }

    private func banner(_ standing: SpotStanding, _ title: String, _ line: String) -> some View {
        Section {
            HStack(spacing: SpotTokens.settingsRowGap) {
                Circle()
                    .fill(SpotTheme.settingsState(standing.readiness))
                    .frame(width: SpotTokens.settingsDot, height: SpotTokens.settingsDot)
                    .frame(width: SpotTokens.settingsRowTile)
                titled(title, line)
                Spacer(minLength: SpotTokens.settingsTrailingGap)
            }
        }
    }

    func spotLine(_ standing: SpotStanding) -> some View {
        row(open: .spotOf(standing.id)) {
            SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsRowTile)
            titled(standing.title, "")
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            SettingsSpotMark(readiness: standing.readiness, isWorded: true)
            chevron
        }
    }

    func keyLine(_ row: SettingRow, isOutOfSpot: Bool = false) -> some View {
        HStack(spacing: SpotTokens.settingsValueGap) {
            if isOutOfSpot, let spot = book.spots.standing(row.spot)?.spot {
                SettingsSpotIcon(spot: spot, side: SpotTokens.settingsRowTile)
            } else {
                rowTile(row)
            }
            titled(isOutOfSpot ? "\(row.name) · \(row.title)" : row.title, book.rows.clash(of: row.item) ?? "")
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            keycaps(row)
        }
        .settingsTarget(row.item, of: book)
    }

    func keycaps(_ row: SettingRow) -> some View {
        let caps = book.value(of: row).caps
        let clash = book.rows.clashing.contains(row.item)
        let isRecording = book.recording == row.item
        let field = SpotRoundShape(radius: SpotTokens.settingsRecordCorner)
        let ink: Color = isRecording ? .accentColor : clash ? SpotTheme.settingsClash : caps.isEmpty ? .secondary : .primary
        let rim: Color = isRecording ? .accentColor : clash ? SpotTheme.settingsClash : Color.primary.opacity(SpotTheme.settingsCapRim)
        return ZStack(alignment: .trailing) {
            Button {
                book.startRecording(row)
            } label: {
                Text(isRecording ? "Type Shortcut" : caps.isEmpty ? "Record Shortcut" : caps.joined())
                    .font(caps.isEmpty || isRecording ? SpotType.settingsLine : SpotType.settingsCap)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .frame(maxWidth: SpotTokens.settingsRecordWidth, minHeight: SpotTokens.settingsRecordHeight, maxHeight: SpotTokens.settingsRecordHeight)
                    .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: field)
                    .overlay(field.strokeBorder(rim, lineWidth: isRecording ? SpotTokens.settingsRecordRing : SpotTokens.settingsRim))
                    .contentShape(field)
            }
            .buttonStyle(.plain)
            .modifier(SpotShake(count: { [book] in book.clashes(of: row.item) }))
            .help(isRecording ? "Press Esc to keep the shortcut, or Delete to remove it" : "Record a new shortcut")
            if !caps.isEmpty, !isRecording {
                Button { act { await $0.remove(row) } } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .padding(.trailing, SpotTokens.settingsRecordClear)
                .help("Remove the shortcut")
            }
        }
    }
}
