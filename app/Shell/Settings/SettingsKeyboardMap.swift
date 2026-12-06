import OpenspotCore
import SwiftUI

struct SettingsKeyboardMap: View {
    let map: KeyMap
    let book: SettingsBook
    @State private var picked: String?

    private static let lines: [[String]] = ["1234567890", "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"].map { $0.map(String.init) }
    private static let faces = ["Shift": "⇧", "Ctrl": "⌃", "Option": "⌥", "Cmd": "⌘"]

    var body: some View {
        let marks = picked.flatMap { map.marks.contains($0) ? $0 : nil } ?? map.marks.first ?? ""
        VStack(alignment: .leading, spacing: SpotTokens.settingsKeyGap) {
            if map.marks.count > 1 {
                Picker("Modifiers", selection: Binding(get: { marks }, set: { picked = $0 })) {
                    ForEach(map.marks, id: \.self) { Text($0.isEmpty ? "Tap" : $0).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .padding(.bottom, SpotTokens.settingsKeyGap)
            }
            ForEach(Self.lines.indices, id: \.self) { index in
                HStack(spacing: SpotTokens.settingsKeyGap) {
                    if index == Self.lines.count - 1 {
                        key("Shift", with: marks, width: SpotTokens.settingsShiftWidth)
                    }
                    ForEach(Self.lines[index], id: \.self) { key($0, with: marks) }
                }
                .padding(.leading, index == Self.lines.count - 1 ? 0 : CGFloat(index) * SpotTokens.settingsKeyStagger)
            }
            HStack(spacing: SpotTokens.settingsKeyGap) {
                ForEach(["Ctrl", "Option", "Cmd"], id: \.self) { key($0, with: marks, width: SpotTokens.settingsModifierWidth) }
                key("Space", with: marks, width: SpotTokens.settingsSpaceWidth)
            }
            legend(with: marks)
                .padding(.top, SpotTokens.settingsKeyGap)
        }
        .padding(.vertical, SpotTokens.settingsRowGap)
    }

    private func legend(with marks: String) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsKeyGap) {
            ForEach(map.keys(with: marks), id: \.row.item) { key, row in
                Button { book.point(at: row) } label: {
                    HStack(spacing: SpotTokens.settingsLookWords) {
                        Text("\(marks)\(key)")
                            .font(SpotType.settingsLine.monospaced())
                            .foregroundStyle(.secondary)
                        icon(of: row)
                        Text("\(row.name) · \(row.title)")
                            .font(SpotType.settingsLine)
                            .lineLimit(1)
                    }
                }
                .buttonStyle(.plain)
                .help("Show its row")
            }
        }
    }

    @ViewBuilder
    private func icon(of row: SettingRow, side: CGFloat = SpotTokens.settingsKeyIcon) -> some View {
        if row.isOfApp {
            AppIconTile(side: side)
        } else if let spot = book.spots.standing(row.spot)?.spot {
            SettingsSpotIcon(spot: spot, side: side)
        } else {
            SettingsTile(symbol: row.icon, color: SpotTheme.settings(.keyboard), side: side)
        }
    }

    private func key(_ name: String, with marks: String, width: CGFloat = SpotTokens.settingsKeySide) -> some View {
        let owners = map.owners(of: name, with: marks)
        let fill: Color = owners.count > 1 ? SpotTheme.settingsKeyClash : owners.isEmpty ? Color.primary.opacity(SpotTheme.settingsQuietFill) : .accentColor
        return Text(Self.faces[name] ?? name)
            .font(SpotType.settingsLine)
            .foregroundStyle(owners.isEmpty ? Color.secondary : SpotTheme.settingsKeyInk)
            .frame(width: width, height: SpotTokens.settingsKeySide)
            .background(fill, in: SpotRoundShape(radius: SpotTokens.settingsKeyRadius))
            .overlay(alignment: .topTrailing) {
                if let owner = owners.first {
                    icon(of: owner)
                        .offset(x: SpotTokens.settingsKeyIconShift, y: -SpotTokens.settingsKeyIconShift)
                }
            }
            .contentShape(Rectangle())
            .onTapGesture { if let owner = owners.first { book.point(at: owner) } }
            .help(owners.isEmpty ? "\(marks)\(name) is free" : "\(marks)\(name) · " + owners.map { "\($0.name) · \($0.title)" }.joined(separator: ", "))
            .accessibilityLabel(owners.isEmpty ? "\(marks)\(name), free" : "\(marks)\(name), " + owners.map(\.name).joined(separator: " and "))
    }
}
