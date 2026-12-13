import Foundation

extension Spot {
    public func signsIn(to url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https", let host = url.host()?.lowercased() else { return false }
        return self.signIns[url.port.map { "\(host):\($0)" } ?? host] != nil
    }
}
