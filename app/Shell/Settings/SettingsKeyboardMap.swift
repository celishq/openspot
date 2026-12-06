import OpenspotCore
import SwiftUI

struct SettingsKeyboardMap: View {
    let map: KeyMap
    @State private var picked: String?

    private static let lines: [[String]] = ["1234567890", "QWERTYUIOP", "ASDFGHJKL", "ZXCVBNM"].map { $0.map(String.init) }

    var body: some View {
        let marks = picked.flatMap { map.marks.contains($0) ? $0 : nil } ?? map.marks.first ?? ""
        VStack(alignment: .leading, spacing: SpotTokens.settingsKeyGap) {
            if map.marks.count > 1 {
                Picker("Modifiers", selection: Binding(get: { marks }, set: { picked = $0 })) {
                    ForEach(map.marks, id: \.self) { Text($0).tag($0) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .fixedSize()
                .padding(.bottom, SpotTokens.settingsKeyGap)
            }
            ForEach(Self.lines.indices, id: \.self) { index in
                HStack(spacing: SpotTokens.settingsKeyGap) {
                    ForEach(Self.lines[index], id: \.self) { key($0, with: marks) }
                }
                .padding(.leading, CGFloat(index) * SpotTokens.settingsKeyStagger)
            }
            key("Space", with: marks, width: SpotTokens.settingsSpaceWidth)
                .padding(.leading, SpotTokens.settingsSpaceLead)
        }
        .padding(.vertical, SpotTokens.settingsRowGap)
    }

    private func key(_ name: String, with marks: String, width: CGFloat = SpotTokens.settingsKeySide) -> some View {
        let owners = map.owners(of: name, with: marks)
        let fill: Color = owners.count > 1 ? SpotTheme.settingsKeyClash : owners.isEmpty ? Color.primary.opacity(SpotTheme.settingsQuietFill) : .accentColor
        return Text(name)
            .font(SpotType.settingsLine)
            .foregroundStyle(owners.isEmpty ? Color.secondary : SpotTheme.settingsKeyInk)
            .frame(width: width, height: SpotTokens.settingsKeySide)
            .background(fill, in: SpotRoundShape(radius: SpotTokens.settingsKeyRadius))
            .help(owners.isEmpty ? "\(marks)\(name) is free" : "\(marks)\(name) · " + owners.map { "\($0.name) · \($0.title)" }.joined(separator: ", "))
            .accessibilityLabel(owners.isEmpty ? "\(marks)\(name), free" : "\(marks)\(name), " + owners.map(\.name).joined(separator: " and "))
    }
}
