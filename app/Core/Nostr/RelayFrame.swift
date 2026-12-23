import Foundation

public enum RelayFrame: Equatable, Sendable {
    case event(String, NostrEvent)
    case end(String)
    case answer(String, isAccepted: Bool, message: String)
    case closed(String, message: String)
    case challenge(String)
    case pong

    static let ping = "ping"

    public init?(text: String) {
        if text == "pong" {
            self = .pong
            return
        }
        guard let frame = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [Any], frame.count >= 2,
              let name = frame[0] as? String, let first = frame[1] as? String else { return nil }
        let message = frame.count > 3 ? frame[3] as? String ?? "" : ""
        switch name {
        case "EVENT":
            guard frame.count == 3, let object = frame[2] as? [String: Any], let data = try? JSONSerialization.data(withJSONObject: object),
                  let event = try? NostrEvent(line: String(decoding: data, as: UTF8.self)) else { return nil }
            self = .event(first, event)
        case "EOSE":
            self = .end(first)
        case "OK":
            guard frame.count >= 3, let isAccepted = frame[2] as? Bool else { return nil }
            self = .answer(first, isAccepted: isAccepted, message: message)
        case "AUTH":
            self = .challenge(first)
        case "CLOSED":
            self = .closed(first, message: frame.count > 2 ? frame[2] as? String ?? "" : "")
        default:
            return nil
        }
    }

    public static func post(_ event: NostrEvent) -> String {
        "[\"EVENT\",\(event.line)]"
    }

    public static func signIn(_ event: NostrEvent) -> String {
        "[\"AUTH\",\(event.line)]"
    }

    public static func ask(_ subscription: String, _ filter: RelayFilter) -> String {
        "[\"REQ\",\(NostrEvent.quoted(subscription)),\(filter.json)]"
    }
}
