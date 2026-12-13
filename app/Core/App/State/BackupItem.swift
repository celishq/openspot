import Foundation

struct BackupItem: PrintedRecord {
    let item: String
    let path: String
    let made: String
    let version: String
    let mac: String

    init(_ found: (backup: Backup, facts: BackupFacts)) {
        item = found.backup.url.lastPathComponent
        path = found.backup.url.path
        made = found.facts.made.formatted(.iso8601)
        version = found.facts.version
        mac = found.facts.mac
    }

    var blocks: [[(String, String?)]] {
        [[("item", item), ("path", path), ("made", made), ("version", version), ("mac", mac)]]
    }
}
