import Foundation
import Observation

@MainActor
@Observable
public final class AccountDraft {
    public let suggestion: String
    public private(set) var typed = ""
    public private(set) var key: AccountKey?
    public private(set) var domain: String?
    public private(set) var check: HandleCheck?
    public private(set) var failure: String?
    public private(set) var isBusy = false
    @ObservationIgnored private let account: Account

    init(account: Account, suggestion: String, key: AccountKey? = nil) {
        self.account = account
        self.suggestion = suggestion
        self.key = key
    }

    public var handle: String {
        typed.isEmpty ? suggestion : typed
    }

    public var canCreate: Bool {
        check?.canCreate == true && !isBusy && key != nil
    }

    public var remark: Remark? {
        if isBusy { return Remark("Claiming @\(handle)…") }
        if let failure { return Remark(failure, symbol: "xmark.circle.fill", tone: .bad) }
        return check?.remark
    }

    @discardableResult
    public func type(_ text: String) -> String {
        let cleaned = AccountHandle.suggestion(from: text)
        if cleaned != typed {
            typed = cleaned
            failure = nil
        }
        return handle
    }

    public func prepare() async {
        let account = account
        domain = await Task.detached(priority: .userInitiated) { account.registries().first?.domain }.value
        guard key == nil else { return }
        key = await Task.detached(priority: .userInitiated) { try? AccountKey.make() }.value
    }

    public func checkHandle() async {
        let asked = handle
        let found = await account.check(asked)
        if asked == handle { check = found }
    }

    @discardableResult
    public func create() async -> Bool {
        guard !isBusy, let key, check?.canCreate != false else { return false }
        isBusy = true
        defer { isBusy = false }
        do {
            try await account.claim(key, handle: handle)
            failure = nil
            return true
        } catch {
            failure = (error as? SpotError)?.reason ?? error.localizedDescription
            return false
        }
    }
}
