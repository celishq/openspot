import OpenspotCore
import SwiftUI

extension SettingsView {
    private static let keeps = [(600, "10 minutes"), (3_600, "1 hour"), (Channel.usualKeep, "1 day"), (Channel.longestKeep, "7 days")]

    @ViewBuilder
    var channelsPage: some View {
        let channels = book.channels
        title(of: .channels)
        group(nil) {
            SettingsTable(selected: Binding(get: { shownChannel?.id }, set: { channel = $0 }), add: "Add Channel", canAdd: !channelName.trimmingCharacters(in: .whitespaces).isEmpty, remove: "Remove Channel", onAdd: addChannel) { id in
                guard let channel = channels.first(where: { $0.id == id }) else { return }
                act { await $0.remove(channel) }
            } rows: {
                ForEach(channels) { channel in
                    HStack(spacing: SpotTokens.pageTrailingGap) {
                        Text(channel.name).lineLimit(1)
                        Spacer(minLength: SpotTokens.pageTrailingGap)
                        Text(book.takers(of: channel).map(\.name).formatted(.list(type: .and)))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .tag(channel.id)
                }
            } empty: {
                if channels.isEmpty {
                    Text("No Channels").foregroundStyle(.secondary)
                }
            } field: {
                Divider().frame(height: SpotTokens.pageTableButton)
                TextField("", text: $channelName, prompt: Text("Name a new channel"))
                    .textFieldStyle(.plain)
                    .labelsHidden()
                    .multilineTextAlignment(.leading)
                    .padding(.horizontal, SpotTokens.pageTrailingGap)
                    .onSubmit(addChannel)
            }
        }
        if let channel = shownChannel {
            group(channel.name) { channelLines(channel) }
                .task(id: channel.server) { await book.readMailDoor(of: channel) }
        }
    }

    private var shownChannel: Channel? {
        book.channels.first { $0.id == channel } ?? book.channels.first
    }

    @ViewBuilder
    private func channelLines(_ channel: Channel) -> some View {
        setting("Send to it", book.isConnected(channel) ? channel.command : "Your Mac isn't connected to this channel now.") {
            Button("Copy Command") { act { await $0.copy(channel.command) } }
        }
        if let address = book.mailAddress(of: channel) {
            setting("Email to it", "\(address)\n\(Channel.mailLog)") {
                Button("Copy Address") { act { await $0.copy(address) } }
            }
        }
        setting("Keep messages", "How long a message waits when your Mac is off.") {
            Picker("", selection: Binding(get: { channel.keep }, set: { keep in act { await $0.change(channel, keep: keep) } })) {
                ForEach(Self.keeps, id: \.0) { Text($0.1).tag($0.0) }
                if !Self.keeps.contains(where: { $0.0 == channel.keep }) { Text(Duration.seconds(channel.keep).formatted(.units(width: .wide))).tag(channel.keep) }
            }
            .labelsHidden()
            .fixedSize()
        }
        setting("New address", "The old address stops at once, so replace it where you use it.") {
            Button("Replace Address…") { asksNewAddress = true }
                .confirmationDialog("Replace the address of \(channel.name)?", isPresented: $asksNewAddress) {
                    Button("Replace Address", role: .destructive) { act { self.channel = await $0.replaceAddress(of: channel)?.id } }
                }
        }
    }

    private func addChannel() {
        let name = channelName.trimmingCharacters(in: .whitespaces)
        guard !name.isEmpty else { return }
        channelName = ""
        act {
            await $0.addChannel(named: name)
            channel = $0.channels.first { $0.name == name }?.id
        }
    }
}
