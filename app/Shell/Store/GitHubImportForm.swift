import OpenspotCore
import SwiftUI

struct GitHubImportForm: View {
    let model: SpotsModel
    @Binding var isShown: Bool
    @State private var link: String
    @State private var folder = ""
    @State private var reading: GitHubLink?
    @State private var isFetching = false

    init(model: SpotsModel, isShown: Binding<Bool>, link: String = "") {
        self.model = model
        _isShown = isShown
        _link = State(initialValue: link)
        _reading = State(initialValue: GitHubLink.readings(of: link).first)
    }

    var body: some View {
        Dialog(title: "Import from GitHub", line: "Openspot fetches each .spot folder of the repository, or only those in the folder you give, once, and shows the review of each. It never checks GitHub for an update.", symbol: "square.and.arrow.down", color: SpotTheme.settings(.general)) {
            TextField("github.com/celishq/openspot/tree/main/examples", text: Binding(get: { link }, set: { read($0) }))
                .textFieldStyle(.roundedBorder)
                .disabled(isFetching)
                .onSubmit(take)
            TextField("Folder in it, such as examples (optional)", text: Binding(get: { folder }, set: { narrow($0) }))
                .textFieldStyle(.roundedBorder)
                .disabled(isFetching)
                .onSubmit(take)
            status
        } buttons: {
            Button("Cancel") { isShown = false }
                .keyboardShortcut(.cancelAction)
            Button("Import", action: take)
                .buttonStyle(.dialogMain)
                .keyboardShortcut(.defaultAction)
                .disabled(reading == nil || isFetching)
        }
    }

    @ViewBuilder
    private var status: some View {
        if isFetching, let reading {
            HStack(spacing: SpotTokens.pageValueGap) {
                ProgressView()
                    .controlSize(.small)
                Text("Fetching \(reading.summary)…")
                    .foregroundStyle(.secondary)
            }
        } else if let reading {
            Text(reading.summary)
                .foregroundStyle(.secondary)
        } else {
            Text(link.isEmpty ? "Paste a link to a public repository." : "Openspot cannot read this as a GitHub link.")
                .foregroundStyle(.secondary)
        }
    }

    private func read(_ text: String) {
        link = text
        update()
    }

    private func narrow(_ text: String) {
        folder = text
        update()
    }

    private func update() {
        let next = GitHubLink.readings(of: link).first?.narrowed(to: folder)
        if next != reading { reading = next }
    }

    private func take() {
        guard let reading, !isFetching else { return }
        isFetching = true
        let text = reading.address
        Task {
            _ = await model.showStore(source: text)
            isFetching = false
            isShown = false
        }
    }
}
