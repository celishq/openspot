import OpenspotCore
import SwiftUI

struct ServersTable: View {
    let book: SettingsBook
    let servers: ServerList
    let reach: [String: ServerCheck]
    let line: String?
    let add: () -> Void
    @State private var selected: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
            Text("Openspot finds spots and confirms handles on each server. It uses the chosen one for your account and Alerts.")
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 0) {
                List(selection: $selected) {
                    ForEach(servers.servers, id: \.address) { row($0).tag($0.address) }
                }
                .listStyle(.bordered(alternatesRowBackgrounds: true))
                .frame(height: SpotTokens.pageTableHeight)
                buttons
            }
            if let line {
                Text(line)
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func row(_ server: ListedServer) -> some View {
        let isChosen = server.address == servers.chosen.address
        let answers = reach[server.address]?.answers == true
        return HStack(spacing: SpotTokens.pageTrailingGap) {
            Button { choose(server) } label: {
                Image(systemName: isChosen ? "inset.filled.circle" : "circle")
                    .foregroundStyle(isChosen ? Color.accentColor : Color.secondary)
            }
            .buttonStyle(.borderless)
            .help(isChosen ? "Chosen" : "Choose \(server.address)")
            .accessibilityLabel(isChosen ? "Chosen" : "Choose \(server.address)")
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text(server.address)
                    .lineLimit(1)
                Text(server.offer.services.map(\.rawValue).joined(separator: " · "))
                    .font(SpotType.pageLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            Circle()
                .fill(answers ? SpotTheme.settingsDone : Color.secondary)
                .frame(width: SpotTokens.hubDot, height: SpotTokens.hubDot)
                .help(answers ? "Answers" : "Doesn't answer")
                .accessibilityLabel(answers ? "Answers" : "Doesn't answer")
        }
    }

    private var buttons: some View {
        HStack(spacing: 0) {
            Button(action: add) {
                Image(systemName: "plus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
            }
            .help("Add a Server")
            .accessibilityLabel("Add a Server")
            Divider().frame(height: SpotTokens.pageTableButton)
            Button {
                guard let selected else { return }
                self.selected = nil
                Task { await book.remove(server: selected) }
            } label: {
                Image(systemName: "minus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
            }
            .disabled(selected == nil || servers.servers.count < 2)
            .keyboardShortcut(.delete, modifiers: .command)
            .help("Remove from Servers (⌘⌫)")
            .accessibilityLabel("Remove from Servers")
        }
        .buttonStyle(.borderless)
    }

    private func choose(_ server: ListedServer) {
        Task { await book.choose(server: server.address) }
    }
}
