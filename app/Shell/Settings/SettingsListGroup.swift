import OpenspotCore
import SwiftUI

struct SettingsListGroup: View {
    let row: SettingRow
    let book: SettingsBook
    let standard: [String]
    let prompts: [String]
    let add: String
    @State private var drafts: [String] = []

    var body: some View {
        Section {
            ForEach(standard, id: \.self) { standard in
                HStack(spacing: SpotTokens.settingsValueGap) {
                    words(of: standard)
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Text("Default").foregroundStyle(.secondary)
                }
            }
            ForEach(book.items(of: row), id: \.self) { item in
                HStack(spacing: SpotTokens.settingsValueGap) {
                    words(of: item)
                    Spacer(minLength: SpotTokens.settingsValueGap)
                    Button(role: .destructive) {
                        Task { await book.remove(item, from: row) }
                    } label: {
                        Image(systemName: "trash")
                            .foregroundStyle(SpotTheme.settingsRemove)
                    }
                    .buttonStyle(.bordered)
                    .tint(SpotTheme.settingsRemove)
                    .help("Remove from \(row.title)")
                    .accessibilityLabel("Remove \(item.split(separator: " ").first.map(String.init) ?? item) from \(row.title)")
                }
            }
            HStack(spacing: SpotTokens.settingsValueGap) {
                ForEach(prompts.indices, id: \.self) { place in
                    TextField("", text: draft(place), prompt: Text(prompts[place]))
                        .labelsHidden()
                        .textFieldStyle(.roundedBorder)
                        .onSubmit(keep)
                }
                Button(add, action: keep)
                    .disabled(!isComplete)
            }
        } header: {
            Text(row.title)
                .font(SpotType.settingsGroup)
                .foregroundStyle(.primary)
        } footer: {
            if let detail = row.detail {
                Text(detail)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .settingsTarget(row.item, of: book)
    }

    private func words(of item: String) -> some View {
        let words = item.split(separator: " ").map(String.init)
        return VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
            Text(words.first ?? item).lineLimit(1).truncationMode(.middle)
            if words.count > 1 {
                Text(words.dropFirst().joined(separator: " "))
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
        }
    }

    private var words: [String] {
        prompts.indices.map { place in place < drafts.count ? drafts[place].trimmingCharacters(in: .whitespaces) : "" }
    }

    private var isComplete: Bool {
        words.allSatisfy { !$0.isEmpty }
    }

    private func draft(_ place: Int) -> Binding<String> {
        Binding(get: { place < drafts.count ? drafts[place] : "" }, set: { value in
            while drafts.count <= place { drafts.append("") }
            drafts[place] = value
        })
    }

    private func keep() {
        guard isComplete else { return }
        let item = words.joined(separator: " ")
        drafts = []
        Task { await book.add(item, to: row) }
    }
}
