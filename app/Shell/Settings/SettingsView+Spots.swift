import OpenspotCore
import SwiftUI

extension SettingsView {
    func spotPage(of standing: SpotStanding) -> some View {
        Group {
            if let entry = model.entry(standing.id) {
                bare {
                    SettingsStage(look: book.looks.first(where: \.isUsed), wallpaper: blurredWallpaper, height: SpotTokens.settingsStageHeight) { _ in
                        let scale = min(1, SpotTokens.settingsStageCard / SpotTokens.height(rows: entry.size.rows))
                        SpotCardView(entry: entry, size: entry.size, index: -1, isPressed: false, takesDrag: false, isDropTarget: false, model: model)
                            .environment(\.spotIsShown, true)
                            .allowsHitTesting(false)
                            .scaleEffect(scale)
                    }
                    .modifier(ManageItemDrag(model: model, id: standing.id))
                    .padding(.bottom, SpotTokens.settingsHeadingGap)
                }
            }
            if inspected == nil {
                title(.card, SettingsSpotIcon(spot: standing.spot, side: SpotTokens.settingsCompactTile), standing.title, standing.detail) {}
            }
            if let banner = standing.banner {
                self.banner(standing, banner.title, banner.line)
            }
            if let inspected {
                facts(of: inspected)
            }
            ForEach(book.rows.groups(of: standing.id)) { rows in
                if rows.id == SettingRows.placesGroup {
                    placesGroup(standing, rows)
                } else {
                    group(rows.id == SettingRows.ownGroup ? nil : rows.id) { lines(rows.rows) { settingLine($0) } }
                }
            }
            hiddenGroup(of: standing)
            if !standing.accesses.isEmpty {
                group("Permissions") {
                    lines(standing.accesses.compactMap(book.access.access)) { accessLine($0) }
                }
            }
            bare {
                HStack {
                    Button("Show in Store") { model.openStorePage(standing.id) }
                    Spacer(minLength: 0)
                    Button("Reset to Defaults") { act { await $0.reset(spot: standing.id) } }
                        .help("Restore the original settings of \(standing.title). Press ⌘Z to undo.")
                }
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
                fix(standing)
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
