import Foundation

struct Site: Sendable {
    let host: String
    let home: URL

    init?(of url: URL) {
        guard let scheme = url.scheme, let host = url.host(), !host.isEmpty, let home = URL(string: "\(scheme)://\(host)/") else { return nil }
        self.host = host.lowercased()
        self.home = home
    }

    var favicon: URL { home.appendingPathComponent("favicon.ico") }
}
