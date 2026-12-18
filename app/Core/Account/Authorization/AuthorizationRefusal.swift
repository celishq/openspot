import Foundation

enum AuthorizationRefusal: Error, Equatable {
    case notHttps(String)
    case undeclared(AuthorizedHost, spot: String)
    case noAccount(AuthorizedHost)

    var reason: String {
        switch self {
        case .notHttps(let url): "Openspot authorizes only to an https link: \(url)."
        case .undeclared(let host, let spot): "\(spot) names no [authorize] host \(host.text). Add \"\(host.text)\" to its [authorize] table."
        case .noAccount(let host): "Openspot has no account to authorize to \(host.text) with. Make one in Settings."
        }
    }
}
