import Foundation
@testable import OpenspotCore

extension AccountStore {
    func keyMadeOnce(handle: String? = nil, on date: Date = Date()) throws -> AccountKey {
        if let key = try key() { return key }
        let key = try AccountKey.make()
        try keep(AccountRecord(key: key, handle: handle, since: AccountRecord.day(of: date)))
        return key
    }
}
