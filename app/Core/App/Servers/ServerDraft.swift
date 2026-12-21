import Foundation
import Observation

@MainActor
@Observable
public final class ServerDraft {
    public private(set) var address = ""
    public private(set) var relay = ""
    public private(set) var blossom = ""
    public private(set) var check: ServerCheck?
    @ObservationIgnored private let read: @Sendable (ServerAddress) async -> ServerCheck

    init(read: @escaping @Sendable (ServerAddress) async -> ServerCheck) {
        self.read = read
    }

    public var remark: Remark? {
        guard let typed = ServerAddress(address) else { return nil }
        return check?.remark(of: typed.text)
    }

    public var server: ListedServer? {
        guard let typed = ServerAddress(address) else { return nil }
        let typedStore = ServerOffer(relay: relay, blossom: blossom, handles: nil, api: nil).store
        let offer = check?.offer
        guard offer != nil || typedStore != nil else { return nil }
        return ListedServer(address: typed.text, offer: ServerOffer(store: typedStore ?? offer?.store, handles: offer?.handles, api: offer?.api))
    }

    public var canAdd: Bool {
        server != nil
    }

    public func type(_ text: String) {
        guard text != address else { return }
        address = text
        if check != nil { check = nil }
    }

    public func type(relay text: String) {
        if text != relay { relay = text }
    }

    public func type(blossom text: String) {
        if text != blossom { blossom = text }
    }

    public func checkAddress() async {
        let asked = address
        guard let typed = ServerAddress(asked) else { return }
        let found = await read(typed)
        if asked == address, found != check { check = found }
    }
}
