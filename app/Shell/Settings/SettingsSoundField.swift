import OpenspotCore
import SwiftUI

struct SettingsSoundField: View {
    let row: SettingRow
    let book: SettingsBook
    @State private var isMissing = false

    var body: some View {
        let chosen = book.chosen(row)
        let sound = Sound(text: chosen.isEmpty ? row.default ?? "" : chosen)
        let file: String? = if case .file(let path)? = sound { path } else { nil }
        HStack(spacing: SpotTokens.pageValueGap) {
            if isMissing {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundStyle(SpotTheme.settingsClash)
                    .help("Openspot can’t find this file, so it plays Glass")
                    .accessibilityLabel("File missing")
            }
            Menu {
                Picker("", selection: Binding(get: { chosen }, set: choose)) {
                    if row.followsApp {
                        Text(row.defaultWord).tag("")
                        Divider()
                    }
                    ForEach(row.choices, id: \.self) { Text($0).tag($0) }
                    if let file, file == chosen {
                        Divider()
                        Text(sound?.name ?? file).tag(file)
                    }
                }
                .pickerStyle(.inline)
                .labelsHidden()
                Divider()
                Button("Choose File…") { chooseFile(from: file) }
            } label: {
                Text(chosen.isEmpty && row.followsApp ? row.defaultWord : sound?.name ?? SettingValue.unset.word)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .accessibilityLabel(row.title)
        }
        .frame(maxWidth: SpotTokens.pageFieldWidth, alignment: .trailing)
        .spotLoad(id: file) {
            isMissing = if let file { await Self.lacks(file) } else { false }
        }
    }

    @concurrent
    private nonisolated static func lacks(_ path: String) async -> Bool {
        !FileManager.default.fileExists(atPath: path)
    }

    private func chooseFile(from path: String?) {
        Task {
            guard let file = await FileDialog.pick(row.pick, at: path) else { return }
            choose(file.path)
        }
    }

    private func choose(_ value: String) {
        if let sound = Sound(text: value.isEmpty ? row.default ?? "" : value) { book.playSample(of: sound) }
        Task { await book.choose(value, for: row) }
    }
}
