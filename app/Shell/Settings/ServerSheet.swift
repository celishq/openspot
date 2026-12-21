import OpenspotCore
import SwiftUI

struct ServerSheet: View {
    let book: SettingsBook
    let close: () -> Void
    @State private var draft: ServerDraft
    @State private var isSeparate = false

    init(book: SettingsBook, close: @escaping () -> Void) {
        self.book = book
        self.close = close
        _draft = State(initialValue: book.serverDraft())
    }

    var body: some View {
        Dialog(title: "Add a Server", line: "Where to find more spots and handles.", symbol: "globe", color: SpotTheme.settings(.developer)) {
            VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
                field("Address", text: Binding(get: { draft.address }, set: { draft.type($0) }), prompt: "example.com")
                if let remark = draft.remark {
                    RemarkLine(remark: remark)
                        .font(SpotType.pageLine)
                    if let offer = draft.check?.offer {
                        chips(offer)
                    }
                }
            }
            DisclosureGroup("Separate addresses", isExpanded: $isSeparate) {
                VStack(alignment: .leading, spacing: SpotTokens.pageValueGap) {
                    field("Relay", text: Binding(get: { draft.relay }, set: { draft.type(relay: $0) }), prompt: "wss://relay.example.com")
                    field("Blossom server", text: Binding(get: { draft.blossom }, set: { draft.type(blossom: $0) }), prompt: "https://blossom.example.com")
                }
                .padding(.top, SpotTokens.pageTrailingGap)
            }
            .font(SpotType.pageLine)
        } buttons: {
            Button("Cancel", action: close)
                .keyboardShortcut(.cancelAction)
            Button("Add", action: add)
                .dialogMain()
                .disabled(!draft.canAdd)
        }
        .task(id: draft.address) {
            try? await Task.sleep(for: SpotTokens.serverCheckPause)
            guard !Task.isCancelled else { return }
            await draft.checkAddress()
        }
    }

    private func field(_ label: String, text: Binding<String>, prompt: String) -> some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
            Text(label)
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
            TextField(label, text: text, prompt: Text(prompt))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .onSubmit(add)
        }
    }

    private func chips(_ offer: ServerOffer) -> some View {
        HStack(spacing: SpotTokens.pageUseGap) {
            ForEach(ServerOffer.Service.allCases, id: \.self) { service in
                let isOffered = offer.services.contains(service)
                Text(service.rawValue)
                    .font(SpotType.pageLine)
                    .strikethrough(!isOffered)
                    .foregroundStyle(isOffered ? Color.primary : Color.secondary)
                    .padding(.horizontal, SpotTokens.pageTrailingGap)
                    .padding(.vertical, SpotTokens.pageLineGap)
                    .background(Color.primary.opacity(SpotTheme.settingsQuietFill), in: Capsule())
            }
        }
    }

    private func add() {
        guard let server = draft.server else { return }
        close()
        Task { await book.add(server: server) }
    }
}
