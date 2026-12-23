import Foundation

public struct ChannelMessage: Equatable, Sendable {
    public let id: String
    public let version: String
    public let channel: String
    public let channelName: String
    public let text: String
    public let sent: Date
    public let expires: Date?
    public let waitsUntil: Date?
    public let isTakenBack: Bool
    let tags: [[String]]

    init(_ message: GiftMessage, version: String, in channel: String, named channelName: String, expires: Date?) {
        id = message.sender
        self.version = version
        self.channel = channel
        self.channelName = channelName
        text = message.content
        sent = Date(timeIntervalSince1970: TimeInterval(message.createdAt))
        self.expires = expires
        waitsUntil = message.value(of: "wait").flatMap(TimeInterval.init).map(Date.init(timeIntervalSince1970:))
        isTakenBack = message.isTakenBack
        tags = message.tags
    }

    var eventName: String {
        isTakenBack ? EventName.channelRemove : EventName.channelMessage
    }

    func value(of name: String) -> String? {
        tags.first { $0.count >= 2 && $0[0] == name }?[1]
    }

    var message: Message {
        let fields: [(String, String?)] = [
            ("value", isTakenBack ? nil : text), ("message", id), ("version", isTakenBack ? nil : version), ("channel", channelName), ("address", channel), ("sent", sent.formatted(.iso8601)),
            ("wait", waitsUntil?.formatted(.iso8601)), ("from", value(of: "from")), ("subject", value(of: "subject"))
        ]
        return Message(eventName, inputs: fields.compactMap { name, value in value.map { TextBlock.Field(key: "openspot.\(name)", value: $0) } })
    }
}
