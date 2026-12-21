import OpenspotCore
import SwiftUI

struct ServersTable: View {
    let book: SettingsBook
    let servers: ServerList
    let checks: [String: ServerCheck]
    let line: String?
    let add: () -> Void
    @State private var selected: String?

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
            Text("Openspot finds spots and confirms handles on each server. It uses the chosen one for your account and Alerts.")
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            SettingsTable(selected: $selected, add: "Add a Server", remove: "Remove from Servers", canRemove: servers.all.count > 1, onAdd: add) { address in
                Task { await book.remove(server: address) }
            } rows: {
                ForEach(servers.all, id: \.address) { row($0).tag($0.address) }
            } empty: {
                EmptyView()
            } field: {
                EmptyView()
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
        let answers = checks[server.address]?.offer != nil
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
                .frame(width: SpotTokens.serverDot, height: SpotTokens.serverDot)
                .help(answers ? "Answers" : "Doesn't answer")
                .accessibilityLabel(answers ? "Answers" : "Doesn't answer")
        }
    }

    private func choose(_ server: ListedServer) {
        Task { await book.choose(server: server.address) }
    }
}
