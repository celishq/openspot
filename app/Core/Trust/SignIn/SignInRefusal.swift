import Foundation

enum SignInRefusal: Error, Equatable {
    case notHttps(String)
    case undeclared(SignInHost, spot: String)
    case signedOut(SignInHost)

    var reason: String {
        switch self {
        case .notHttps(let url): "Openspot signs in only to an https link: \(url)."
        case .undeclared(let host, let spot): "\(spot) names no [sign-in] host \(host.text). Add \"\(host.text)\" to its [sign-in] table."
        case .signedOut(let host): "Openspot has no account to sign in to \(host.text) with. Make one in Settings."
        }
    }
}
