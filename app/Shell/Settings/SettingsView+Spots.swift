import OpenspotCore
import SwiftUI

extension SettingsView {
    @ViewBuilder
    func spotPage(of standing: SpotStanding) -> some View {
        ForEach(inspected.parts, id: \.self) { part in
            self.part(part, of: standing, inspected)
        }
    }

    @ViewBuilder
    private func part(_ part: HubPart, of standing: SpotStanding, _ item: HubListItem) -> some View {
        switch part {
        case .stage, .title:
            HubHero(model: model, item: item, part: part, wallpaper: wallpaper)
        case .banner:
            if let banner = standing.banner {
                self.banner(standing, banner.title, banner.line)
            }
        case .settings:
            ForEach(book.rows.ownGroups(of: standing.id), id: \.[0].item) { rows in
                if rows[0].kind == .items {
                    group(rows[0].title) { SettingItemsView(model: model, row: rows[0], items: book.settingItems[rows[0].item]) }
                } else {
                    group(SettingRows.ownGroup) { lines(rows) { settingLine($0) } }
                }
            }
        case .openIt:
            openItGroup(book.rows.openRows(of: standing.id, hasPanel: item.panelAct != nil), alias: book.rows.aliasRow(of: standing.id), item)
            actionsGroup(of: standing)
        case .hidden:
            hiddenGroup(of: standing)
        case .permissions:
            permissionsGroup(of: standing)
        case .about:
            HubAbout(model: model, item: item)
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
            HStack(spacing: SpotTokens.pageRowGap) {
                Circle()
                    .fill(SpotTheme.settingsState(standing.readiness))
                    .frame(width: SpotTokens.pageDot, height: SpotTokens.pageDot)
                    .frame(width: SpotTokens.pageRowTile)
                titled(title, line)
                Spacer(minLength: SpotTokens.pageTrailingGap)
            }
        }
    }

    func spotLine(_ standing: SpotStanding) -> some View {
        row(open: .spotOf(standing.id)) {
            SpotIcon(spot: standing.spot, side: SpotTokens.pageRowTile)
            titled(standing.title, "")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            SettingsSpotMark(readiness: standing.readiness)
            chevron
        }
    }

    func keyLine(_ row: SettingRow, isOutOfSpot: Bool = false) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            if isOutOfSpot, let spot = book.spots.standing(row.spot)?.spot {
                SpotIcon(spot: spot, side: SpotTokens.pageRowTile)
            } else {
                rowTile(row)
            }
            titled(isOutOfSpot ? "\(row.name) · \(row.title)" : row.title, book.rows.keyNote(of: row.item) ?? "")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            keycaps(row)
        }
        .settingsTarget(row.item, of: book)
    }

    func keycaps(_ row: SettingRow) -> some View {
        let caps = book.value(of: row).caps
        let clash = book.rows.clash(of: row.item) != nil
        let isRecording = book.recording == row.item
        let field = SpotRoundShape(radius: SpotTokens.pageRecordCorner)
        let ink: Color = isRecording ? .accentColor : clash ? SpotTheme.settingsClash : caps.isEmpty ? .secondary : .primary
        let rim: Color = isRecording ? .accentColor : clash ? SpotTheme.settingsClash : Color.primary.opacity(SpotTheme.settingsCapRim)
        return ZStack(alignment: .trailing) {
            Button {
                book.startRecording(row)
            } label: {
                Text(isRecording ? (row.isSpotKey ? "Type Shortcut or Shake" : "Type Shortcut") : caps.isEmpty ? "Record Shortcut" : caps.joined())
                    .font(caps.isEmpty || isRecording ? SpotType.pageLine : SpotType.pageCap)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .frame(maxWidth: SpotTokens.pageRecordWidth, minHeight: SpotTokens.pageRecordHeight, maxHeight: SpotTokens.pageRecordHeight)
                    .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: field)
                    .overlay(field.strokeBorder(rim, lineWidth: isRecording ? SpotTokens.pageRecordRing : SpotTokens.pageRim))
                    .contentShape(field)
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
