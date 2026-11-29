import OpenspotCore
import SwiftUI

struct StoreLinkForm: View {
    let store: Store
    @Binding var isShown: Bool
    let back: () -> Void
    @State private var link: String
    @State private var reading: GitHubLink?
    @State private var isFetching = false
    @State private var failure: String?

    init(store: Store, isShown: Binding<Bool>, link: String, back: @escaping () -> Void) {
        self.store = store
        _isShown = isShown
        self.back = back
        _link = State(initialValue: link)
        _reading = State(initialValue: GitHubLink.readings(of: link).first)
    }

    var body: some View {
        StoreSheet(title: "Add a GitHub repository", line: "Openspot lists each .spot folder of the repository, or of the folder the link names, and checks it for a new commit once an hour.") {
            TextField("github.com/celishq/openspot/tree/main/examples", text: Binding(get: { link }, set: { read($0) }))
                .textFieldStyle(.roundedBorder)
                .disabled(isFetching)
                .onSubmit(add)
            status
        } buttons: {
            Button("Back", action: back)
                .disabled(isFetching)
            Spacer(minLength: 0)
            Button("Cancel") { isShown = false }
                .keyboardShortcut(.cancelAction)
            Button("Add", action: add)
                .keyboardShortcut(.defaultAction)
                .disabled(reading == nil || isFetching)
        }
    }

    @ViewBuilder
    private var status: some View {
        if let failure {
            Text(failure)
                .foregroundStyle(SpotTheme.settingsLate)
                .fixedSize(horizontal: false, vertical: true)
        } else if isFetching, let reading {
            HStack(spacing: SpotTokens.settingsValueGap) {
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
        let next = GitHubLink.readings(of: text).first
        if next != reading { reading = next }
        if failure != nil { failure = nil }
    }

    private func add() {
        guard reading != nil, !isFetching else { return }
        isFetching = true
        failure = nil
        let text = link
        Task {
            failure = await store.addSource(text)
            isFetching = false
            if failure == nil { isShown = false }
        }
    }
}
