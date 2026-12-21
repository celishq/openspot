import OpenspotCore
import SwiftUI

extension SettingsView {
    var developerPage: some View {
        Group {
            title(of: .developer)
            let plain = book.rows.singleRows(in: .developer)
            if !plain.isEmpty {
                group(nil) { lines(plain) { settingLine($0) } }
            }
            if let servers = book.servers {
                group("Servers") {
                    ServersTable(book: book, servers: servers, checks: book.checks, line: book.serverLine) { isServerAsked = true }
                }
            }
        }
    }
}
